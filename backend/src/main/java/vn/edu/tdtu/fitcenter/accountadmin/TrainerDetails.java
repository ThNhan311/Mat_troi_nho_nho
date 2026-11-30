package vn.edu.tdtu.fitcenter.accountadmin;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;
import vn.edu.tdtu.fitcenter.checkin.CheckinFailure;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;

/** DB is authoritative once a row exists; legacy files are immutable import sources only. */
@Repository
public class TrainerDetails {
    private final JdbcTemplate jdbc;
    private final Properties legacyPhones=new Properties(), legacyGenders=new Properties();
    private final String sourceDigest;
    public TrainerDetails(JdbcTemplate jdbc,
            @Value("${fitcenter.trainer-phones.file:${user.home}/.fitcenter/trainer-phones.properties}") Path phones,
            @Value("${fitcenter.trainer-genders.file:${user.home}/.fitcenter/trainer-genders.properties}") Path genders) {
        this.jdbc=jdbc;
        try {
            var digest=MessageDigest.getInstance("SHA-256");
            for(var item:List.of(Map.entry(phones,legacyPhones),Map.entry(genders,legacyGenders))) {
                byte[] bytes=Files.exists(item.getKey())?Files.readAllBytes(item.getKey()):new byte[0];
                digest.update(Integer.toString(bytes.length).getBytes(StandardCharsets.US_ASCII));digest.update((byte)0);digest.update(bytes);
                try(var in=new java.io.ByteArrayInputStream(bytes)){item.getValue().load(in);}
            }
            sourceDigest=HexFormat.of().formatHex(digest.digest());
        } catch(Exception ex) {throw new IllegalStateException("Legacy trainer data cannot be read; no data changed",ex);}
    }
    private boolean ready(){return Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass('public.trainer_details') IS NOT NULL",Boolean.class));}
    private static String field(String field){if(!Set.of("phone","gender").contains(field))throw new IllegalArgumentException("Unknown field");return field;}
    public Optional<String> find(UUID id,String field){
        field(field);
        if(ready()) {
            var rows=jdbc.queryForList("SELECT phone,gender FROM trainer_details WHERE pt_id=?",id);
            if(!rows.isEmpty())return Optional.ofNullable((String)rows.getFirst().get(field));
        }
        return Optional.ofNullable((field.equals("phone")?legacyPhones:legacyGenders).getProperty(id.toString()));
    }
    @Transactional
    public void save(UUID id,String field,String value){
        field(field);
        if(!ready())throw new CheckinFailure(503,"ERR_TRAINER_DETAILS_UNAVAILABLE","Apply the approved additive profile migration before editing trainer details");
        String phone=legacyPhones.getProperty(id.toString()),gender=legacyGenders.getProperty(id.toString());
        jdbc.update("INSERT INTO trainer_details(pt_id,phone,gender,legacy_source_digest) VALUES(?,?,?,?) ON CONFLICT(pt_id) DO NOTHING",id,phone,gender,sourceDigest);
        jdbc.update("UPDATE trainer_details SET "+field+"=?,updated_at=now() WHERE pt_id=?",value,id);
        // No mutable cache, filesystem write or after-commit publication: reads observe DB commit/rollback.
    }
    @Transactional
    public void remove(UUID id,String field){
        // The profile FK already cascades on account deletion. Never rewrite legacy backup files.
        if(ready())jdbc.update("UPDATE trainer_details SET "+field(field)+"=NULL,updated_at=now() WHERE pt_id=?",id);
    }
}
