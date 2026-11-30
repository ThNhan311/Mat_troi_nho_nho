package vn.edu.tdtu.fitcenter.prreview;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.flywaydb.core.Flyway;
import org.postgresql.ds.PGSimpleDataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import java.util.*;import java.nio.file.*;
import static org.junit.jupiter.api.Assertions.*;
/** Fresh schemas inside the exact owned empty-test DB. No reset/clean/history edits. */
@EnabledIfEnvironmentVariable(named="RUN_PR10_POSTGRES_TESTS",matches="true")
class Pr10MigrationPostgresTest {
 static final String[] LOCATIONS={"classpath:db/migration","classpath:db/activation-rehearsal","classpath:db/membership-rehearsal","classpath:db/member-activation-rehearsal","classpath:db/renewal-rehearsal","classpath:db/checkin-rehearsal","classpath:db/enrollment-rehearsal","classpath:db/profile-rehearsal"};
 record Target(PGSimpleDataSource ds,JdbcTemplate jdbc,String schema){}
 Target fresh()throws Exception{
  String url=System.getenv("PR10_EMPTY_DB_URL");var uri=java.net.URI.create(url.substring(5));
  assertEquals("127.0.0.1",uri.getHost());assertEquals(15451,uri.getPort());assertTrue(uri.getPath().matches("/fitcenter_pr10_[a-f0-9]{12}_empty_test"));assertEquals(21,Runtime.version().feature());
  String schema="pr10_"+UUID.randomUUID().toString().replace("-","");
  var ds=new PGSimpleDataSource();ds.setURL(url);ds.setUser(System.getenv("DB_USERNAME"));ds.setPassword(System.getenv("DB_PASSWORD"));ds.setCurrentSchema(schema+",public");
  var j=new JdbcTemplate(ds);assertEquals("fitcenter_pr10_app",j.queryForObject("SELECT current_user",String.class));
  j.execute("CREATE SCHEMA "+schema);
  Files.writeString(Path.of(System.getenv("PR10_PRIVATE_DIRECTORY"),"migration-schemas.private.txt"),schema+"\n",StandardOpenOption.CREATE,StandardOpenOption.APPEND);
  return new Target(ds,j,schema);
 }
 Flyway migrate(Target t,String target){var config=Flyway.configure().dataSource(t.ds()).defaultSchema(t.schema()).schemas(t.schema()).locations(LOCATIONS).outOfOrder(false).cleanDisabled(true);if(target!=null)config.target(target);var f=config.load();f.migrate();return f;}
 Map<String,List<String>> snapshot(Target t){
  var out=new TreeMap<String,List<String>>();
  for(String table:t.jdbc().queryForList("SELECT tablename FROM pg_tables WHERE schemaname=? AND tablename<>'flyway_schema_history' ORDER BY tablename",String.class,t.schema()))
   out.put(table,t.jdbc().queryForList("SELECT row_to_json(t)::text FROM "+table+" t ORDER BY row_to_json(t)::text",String.class));
  return out;
 }
 @Test void emptyDatabaseInstallsOnlyApprovedThirteenMigrations()throws Exception{
  var t=fresh();var f=migrate(t,null);assertTrue(f.validateWithResult().validationSuccessful);
  assertEquals("1,2,3,4,5,6,8,9,10,11,12,13,15",t.jdbc().queryForObject("SELECT string_agg(version,',' ORDER BY installed_rank) FROM flyway_schema_history WHERE success",String.class));
  assertNotNull(t.jdbc().queryForObject("SELECT to_regclass('trainer_details')::text",String.class));assertNull(t.jdbc().queryForObject("SELECT to_regclass('membership_periods')::text",String.class));
 }
 @Test void oldPeriodsReceiptSnapshotsActivationAndAttendanceSurviveAdditiveUpgrade()throws Exception{
  var t=fresh();migrate(t,"6");var j=t.jdbc();UUID memberUser=UUID.randomUUID(),ptUser=UUID.randomUUID(),member=UUID.randomUUID(),pt=UUID.randomUUID(),plan=UUID.randomUUID(),membership=UUID.randomUUID(),payment=UUID.randomUUID();
  j.update("INSERT INTO users(id,email,password_hash,role,status) VALUES(?,'migration-member@example.invalid','synthetic-not-a-credential','MEMBER','ACTIVE'),(?,'migration-pt@example.invalid','synthetic-not-a-credential','PT','DISABLED')",memberUser,ptUser);
  j.update("INSERT INTO members(id,user_id,full_name) VALUES(?,?,'Migration member')",member,memberUser);j.update("INSERT INTO personal_trainers(id,user_id,full_name) VALUES(?,?,'Migration trainer')",pt,ptUser);
  j.update("INSERT INTO membership_plans(id,name,duration_days,price) VALUES(?,'Original plan',31,100)",plan);
  j.update("INSERT INTO memberships(id,member_id,plan_id,start_date,expiry_date,status) VALUES(?,?,?,'2030-01-01','2030-01-31','ACTIVE')",membership,member,plan);
  j.update("INSERT INTO payment_transactions(id,member_id,plan_id,membership_id,provider,provider_ref,amount,status,period_start,period_end) VALUES(?,?,?,?,'COUNTER','migration-receipt',100,'SUCCESS','2030-01-01','2030-01-31')",payment,member,plan,membership);
  j.update("INSERT INTO attendance_records(member_id,source,dedupe_key) VALUES(?,'FACE','migration-attendance')",member);
  var six=snapshot(t);migrate(t,"9");for(var e:six.entrySet())assertEquals(e.getValue(),snapshot(t).get(e.getKey()),e.getKey());
  j.update("INSERT INTO pt_account_activation(user_id,send_window_started_at,send_count,last_sent_at,otp_digest,otp_expires_at) VALUES(?,now(),1,now(),'digest-not-plaintext',now()+interval '5 minutes')",ptUser);
  j.update("INSERT INTO membership_initial_activations(member_id,membership_id,payment_transaction_id,idempotency_key,request_fingerprint,receipt_ref,receipt_key,confirmed_by_user_id,confirmed_at,listed_price_snapshot,duration_days_snapshot,currency,response_snapshot) VALUES(?,?,?,?,?,'Original receipt','Original receipt',?,now(),100,31,'VND',?::jsonb)",member,membership,payment,UUID.randomUUID(),"0".repeat(64),memberUser,"{\"planSnapshot\":{\"name\":\"Original plan\"}}");
  migrate(t,"13");assertEquals("INITIAL_COUNTER",j.queryForObject("SELECT source FROM membership_paid_periods WHERE payment_transaction_id=?",String.class,payment));
  var before=snapshot(t);migrate(t,null);var after=snapshot(t);for(var e:before.entrySet())assertEquals(e.getValue(),after.get(e.getKey()),e.getKey());
  assertEquals(0,j.queryForObject("SELECT count(*) FROM trainer_details",Integer.class));assertEquals(0,j.queryForObject("SELECT count(*) FROM kiosk_scan_requests",Integer.class));
  assertEquals("2030-01-01/2030-01-31",j.queryForObject("SELECT period_start::text||'/'||period_end::text FROM payment_transactions WHERE id=?",String.class,payment));
 }
}
