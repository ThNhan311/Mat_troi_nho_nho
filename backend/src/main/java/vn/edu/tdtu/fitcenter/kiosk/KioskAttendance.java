package vn.edu.tdtu.fitcenter.kiosk;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import vn.edu.tdtu.fitcenter.checkin.CheckinFailure;
import vn.edu.tdtu.fitcenter.checkin.MemberAccessPolicy;
import vn.edu.tdtu.fitcenter.domain.enums.Role;
import java.nio.file.*;
import java.time.*;
import java.time.temporal.ChronoUnit;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;

/** Unverified local kiosk only, never a liveness/identity proof or real-door authorization. */
@Component
@ConditionalOnProperty(name="fitcenter.kiosk.enabled",havingValue="true")
public class KioskAttendance {
    static final Duration REPEAT_WINDOW=Duration.ofMinutes(30);
    public static final String KIOSK_ID="local-kiosk-no-liveness";
    public record Visit(UUID profileId,Instant at){}
    public record Scan(KioskMembers.Card card,Instant checkedAt,boolean replayed,boolean attendanceCreated){}
    private final JdbcTemplate jdbc;private final Clock clock;private final MemberAccessPolicy access;
    private final Path legacyTrainerLog;
    public KioskAttendance(JdbcTemplate jdbc,Clock clock,MemberAccessPolicy access,
            @Value("${fitcenter.kiosk.trainer-log:${user.home}/.fitcenter/kiosk-trainer-visits.csv}") Path trainerLog){
        this.jdbc=jdbc;this.clock=clock;this.access=access;this.legacyTrainerLog=trainerLog.toAbsolutePath();
    }
    private static OffsetDateTime at(Instant value){return OffsetDateTime.ofInstant(value,ZoneOffset.UTC);}
    private static String fingerprint(UUID profile){
        try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest((KIOSK_ID+"|"+profile).getBytes(StandardCharsets.US_ASCII)));}
        catch(Exception error){throw new IllegalStateException("Digest unavailable");}
    }
    @Transactional(timeout=10)
    public Scan scan(UUID profile,UUID requestId){
        if(!Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass('public.kiosk_scan_requests') IS NOT NULL",Boolean.class)))
            throw new CheckinFailure(503,"ERR_KIOSK_SCHEMA_UNAVAILABLE","Approved kiosk schema is not available");
        // Technical idempotency guard, then Member -> Membership (same order as F01/R03/R04).
        jdbc.queryForList("SELECT pg_advisory_xact_lock(hashtextextended(?,0))","KIOSK:"+requestId);
        var old=jdbc.queryForList("SELECT request_fingerprint,access_allowed FROM kiosk_scan_requests WHERE request_id=?",requestId);
        if(!old.isEmpty()&&!fingerprint(profile).equals(old.getFirst().get("request_fingerprint")))
            throw new CheckinFailure(409,"ERR_CHECKIN_REQUEST_REUSED","Request ID belongs to a different scan");
        var member=access.lock(profile);
        KioskMembers.Card card;Role role;Instant checkedAt;
        if(member!=null){
            // This is the decision time, after Member/Membership waits, never the earlier display Card.
            checkedAt=clock.instant().truncatedTo(ChronoUnit.MICROS);
            var decision=access.evaluate(member,checkedAt);role=Role.MEMBER;
            card=new KioskMembers.Card(profile,member.name(),role,decision.allowed(),decision.validUntil());
        }else{
            var trainers=jdbc.queryForList("SELECT user_id,full_name FROM personal_trainers WHERE id=? FOR NO KEY UPDATE",profile);
            if(trainers.isEmpty())throw new CheckinFailure(404,"ERR_KIOSK_PROFILE_NOT_FOUND","Profile not found");
            checkedAt=clock.instant().truncatedTo(ChronoUnit.MICROS);role=Role.PT;
            var users=jdbc.queryForList("SELECT role,status FROM users WHERE id=?",trainers.getFirst().get("user_id"));
            boolean active=users.size()==1&&"PT".equals(users.getFirst().get("role"))&&"ACTIVE".equals(users.getFirst().get("status"));
            card=new KioskMembers.Card(profile,(String)trainers.getFirst().get("full_name"),role,active,null);
        }
        if(!old.isEmpty()){
            // As in Core, recheck on every replay; a previously denied ID never grants new rights.
            if(!Boolean.TRUE.equals(old.getFirst().get("access_allowed")))card=new KioskMembers.Card(profile,card.fullName(),role,false,null);
            return new Scan(card,checkedAt,true,false);
        }
        UUID attendance=null,trainerVisit=null;boolean created=false;
        if(card.membershipValid()){
            String table=role==Role.MEMBER?"attendance_records":"kiosk_trainer_visits";
            String owner=role==Role.MEMBER?"member_id":"pt_id";
            var recent=jdbc.queryForList("SELECT id,checked_in_at FROM "+table+" WHERE "+owner+"=? ORDER BY checked_in_at DESC,id DESC LIMIT 1",profile);
            boolean duplicate=!recent.isEmpty()&&checkedAt.isBefore(((java.sql.Timestamp)recent.getFirst().get("checked_in_at")).toInstant().plus(REPEAT_WINDOW));
            UUID visit=duplicate?(UUID)recent.getFirst().get("id"):UUID.randomUUID();
            if(!duplicate){
                if(role==Role.MEMBER)jdbc.update("INSERT INTO attendance_records(id,member_id,checked_in_at,source,kiosk_id,dedupe_key) VALUES(?,?,?,'FACE',?,?)",visit,profile,at(checkedAt),KIOSK_ID,"kiosk:"+requestId);
                else jdbc.update("INSERT INTO kiosk_trainer_visits(id,pt_id,checked_in_at) VALUES(?,?,?)",visit,profile,at(checkedAt));
                created=true;
            }
            if(role==Role.MEMBER)attendance=visit;else trainerVisit=visit;
        }
        jdbc.update("INSERT INTO kiosk_scan_requests(request_id,profile_id,request_fingerprint,member_id,pt_id,attendance_id,trainer_visit_id,access_allowed,checked_at) VALUES(?,?,?,?,?,?,?,?,?)",
                requestId,profile,fingerprint(profile),role==Role.MEMBER?profile:null,role==Role.PT?profile:null,attendance,trainerVisit,card.membershipValid(),at(checkedAt));
        return new Scan(card,checkedAt,false,created);
    }
    public List<Visit> trainerVisits(){
        var result=new ArrayList<Visit>();
        // Read-only preservation of legacy rows; new writes are always transactional DB rows.
        if(Files.exists(legacyTrainerLog))try{
            for(var line:Files.readAllLines(legacyTrainerLog)){var parts=line.split(",");if(parts.length==2)result.add(new Visit(UUID.fromString(parts[0]),Instant.parse(parts[1])));}
        }catch(java.io.IOException ex){throw new IllegalStateException("Legacy trainer visits cannot be read",ex);}
        if(Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass('public.kiosk_trainer_visits') IS NOT NULL",Boolean.class)))
            for(var row:jdbc.queryForList("SELECT pt_id,checked_in_at FROM kiosk_trainer_visits ORDER BY checked_in_at,id"))result.add(new Visit((UUID)row.get("pt_id"),((java.sql.Timestamp)row.get("checked_in_at")).toInstant()));
        return result.stream().distinct().toList();
    }
}
