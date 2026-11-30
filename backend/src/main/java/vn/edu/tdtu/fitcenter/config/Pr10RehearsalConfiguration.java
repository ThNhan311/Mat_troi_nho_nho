package vn.edu.tdtu.fitcenter.config;
import org.springframework.context.annotation.*;
import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.core.env.Environment;
import java.util.*;
/** A separate, exact test resource namespace; never reuses the user's demo database. */
@Configuration @Profile("pr10-rehearsal")
public class Pr10RehearsalConfiguration {
 public static void verifyDataSource(javax.sql.DataSource source,Environment env){
  if(env.getActiveProfiles().length!=1||!Arrays.asList(env.getActiveProfiles()).contains("pr10-rehearsal")||!env.getProperty("fitcenter.pr10.guard-verified",Boolean.class,false))throw new IllegalStateException("Explicit PR10 guard required");
  try(var c=source.getConnection();var s=c.createStatement()){
   var u=java.net.URI.create(c.getMetaData().getURL().substring(5));
   if(!"127.0.0.1".equals(u.getHost())||u.getPort()!=15451||u.getUserInfo()!=null||!u.getPath().matches("/fitcenter_pr10_[a-f0-9]{12}_(empty|history)_test"))throw new IllegalStateException("Dedicated PR10 target required");
   try(var rows=s.executeQuery("SELECT current_user,rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls FROM pg_roles WHERE rolname=current_user")){
    if(!rows.next()||!"fitcenter_pr10_app".equals(rows.getString(1))||rows.getBoolean(2))throw new IllegalStateException("PR10 app role required");
   }
  }catch(java.sql.SQLException error){throw new IllegalStateException("PR10 datasource guard failed; SQLSTATE="+error.getSQLState());}
 }
 @Bean FlywayMigrationStrategy pr10Migration(Environment env){return flyway->{
  if(env.getActiveProfiles().length!=1||!env.getProperty("fitcenter.pr10.guard-verified",Boolean.class,false))throw new IllegalStateException("Guarded PR10 runner required");
  for(String property:List.of("fitcenter.checkin.enabled","fitcenter.checkin.test-adapter.enabled","fitcenter.enrollment.enabled","fitcenter.face-service.enabled","fitcenter.mail.smtp.enabled"))if(env.getProperty(property,Boolean.class,false))throw new IllegalStateException("Real Face/SMTP must remain off in PR10 test");
  var expected=Set.of("classpath:db/migration","classpath:db/activation-rehearsal","classpath:db/membership-rehearsal","classpath:db/member-activation-rehearsal","classpath:db/renewal-rehearsal","classpath:db/checkin-rehearsal","classpath:db/enrollment-rehearsal","classpath:db/profile-rehearsal");
  var actual=new HashSet<String>();for(var l:flyway.getConfiguration().getLocations())actual.add(l.getDescriptor());
  if(!actual.equals(expected)||flyway.getConfiguration().isOutOfOrder()||!flyway.getConfiguration().isCleanDisabled())throw new IllegalStateException("Unexpected PR10 migration policy");
  try(var c=flyway.getConfiguration().getDataSource().getConnection();var s=c.createStatement()){
   var u=java.net.URI.create(c.getMetaData().getURL().substring(5));
   if(!u.getScheme().equals("postgresql")||!"127.0.0.1".equals(u.getHost())||u.getPort()!=15451||u.getUserInfo()!=null||u.getFragment()!=null||!u.getPath().matches("/fitcenter_pr10_[a-f0-9]{12}_(empty|history)_test"))throw new IllegalStateException("Dedicated PR10 database required");
   try(var rows=s.executeQuery("SELECT current_database(),current_user,rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls FROM pg_roles WHERE rolname=current_user")){
    if(!rows.next()||!u.getPath().equals("/"+rows.getString(1))||!rows.getString(2).equals("fitcenter_pr10_app")||rows.getBoolean(3))throw new IllegalStateException("PR10 role/target mismatch");
   }
   try(var rows=s.executeQuery("SELECT to_regclass('public.flyway_schema_history') IS NOT NULL")){rows.next();if(rows.getBoolean(1))try(var q=c.createStatement();var versions=q.executeQuery("SELECT string_agg(version,',' ORDER BY installed_rank) FROM flyway_schema_history WHERE success")){
    versions.next();String v=versions.getString(1);if(v!=null&&!Set.of("1,2,3,4,5,6,8,9,10,11,12,13","1,2,3,4,5,6,8,9,10,11,12,13,15").contains(v))throw new IllegalStateException("Unapproved database history");
   }}
  }catch(java.sql.SQLException e){throw new IllegalStateException("PR10 datasource validation failed; SQLSTATE="+e.getSQLState());}
  flyway.migrate();
 };}
}
