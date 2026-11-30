package vn.edu.tdtu.fitcenter.checkin;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import vn.edu.tdtu.fitcenter.renewal.MembershipPeriodService;
import java.time.*;
import java.util.*;
/** Shared entitlement rules. Caller holds Member then Membership locks until its write commits. */
@Service
public class MemberAccessPolicy {
    public record Locked(UUID memberId,UUID userId,String name,List<Map<String,Object>> memberships){}
    public record Decision(boolean allowed,LocalDate validUntil,String reason){}
    private final JdbcTemplate jdbc;private final MembershipPeriodService periods;
    public MemberAccessPolicy(JdbcTemplate jdbc,MembershipPeriodService periods){this.jdbc=jdbc;this.periods=periods;}
    public Locked lock(UUID id){
        var rows=jdbc.queryForList("SELECT user_id,full_name FROM members WHERE id=? FOR NO KEY UPDATE",id);
        if(rows.isEmpty())return null;
        var memberships=jdbc.queryForList("SELECT id,start_date,expiry_date,status FROM memberships WHERE member_id=? AND status<>'CANCELLED' ORDER BY id FOR UPDATE",id);
        return new Locked(id,(UUID)rows.getFirst().get("user_id"),(String)rows.getFirst().get("full_name"),memberships);
    }
    public Decision evaluate(Locked member,Instant checkedAt){
        if(member==null)return new Decision(false,null,"UNKNOWN_IDENTITY");
        var users=jdbc.queryForList("SELECT status,role FROM users WHERE id=?",member.userId());
        if(users.size()!=1||!"MEMBER".equals(users.getFirst().get("role"))||!"ACTIVE".equals(users.getFirst().get("status")))
            return new Decision(false,null,"ACCOUNT_INACTIVE");
        var today=LocalDate.ofInstant(checkedAt,ZoneId.of("Asia/Ho_Chi_Minh"));
        boolean uncovered=false;
        for(var row:member.memberships()){
            var start=row.get("start_date")==null?null:((java.sql.Date)row.get("start_date")).toLocalDate();
            var end=row.get("expiry_date")==null?null:((java.sql.Date)row.get("expiry_date")).toLocalDate();
            if(!"ACTIVE".equals(row.get("status"))||start==null||end==null||today.isBefore(start)||today.isAfter(end))continue;
            if(periods.enabled()&&periods.covered((UUID)row.get("id"),today,today))return new Decision(true,end,null);
            uncovered=true;
        }
        return new Decision(false,null,uncovered?"PAID_COVERAGE_MISSING":"MEMBERSHIP_INACTIVE");
    }
}
