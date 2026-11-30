package vn.edu.tdtu.fitcenter.prreview;

import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.*;
import org.springframework.transaction.support.TransactionTemplate;
import vn.edu.tdtu.fitcenter.accountadmin.TrainerDetails;
import javax.sql.DataSource;
import java.net.*;import java.net.http.*;import java.nio.file.*;import java.time.*;
import java.util.*;import java.util.concurrent.*;import java.util.concurrent.atomic.AtomicReference;
import java.math.BigDecimal;
import tools.jackson.databind.ObjectMapper;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("pr10-rehearsal")
@EnabledIfEnvironmentVariable(named="RUN_PR10_POSTGRES_TESTS",matches="true")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class Pr10PostgresHttpTest {
 static final Instant BASE=Instant.parse("2030-01-31T16:59:00Z");
 static class MovingClock extends Clock {
  final AtomicReference<Instant> time=new AtomicReference<>(BASE);
  public ZoneId getZone(){return ZoneOffset.UTC;}public Clock withZone(ZoneId zone){return this;}public Instant instant(){return time.get();}
 }
 static class Mail implements vn.edu.tdtu.fitcenter.activation.ActivationMailer {
  final ConcurrentHashMap<String,String> inbox=new ConcurrentHashMap<>();
  public void send(String email,String otp){assertTrue(email.endsWith("@example.invalid"));inbox.put(email,otp);}
 }
 @TestConfiguration static class Clocks {
  @Bean @Primary MovingClock movingClock(){return new MovingClock();}
  @Bean @Primary Mail mail(){return new Mail();}
 }
 @Autowired JdbcTemplate jdbc;@Autowired DataSource source;@Autowired PasswordEncoder encoder;@Autowired ObjectMapper json;
 @Autowired Mail mail;@Autowired PlatformTransactionManager manager;@Autowired MovingClock clock;
 @LocalServerPort int port;
 HttpClient http=HttpClient.newHttpClient();UUID admin;String token;
 final String password="private-synthetic-test-password";final List<UUID> owned=new ArrayList<>();
 record Reply(int code,Map<String,Object> body,HttpHeaders headers){}
 record Fixture(UUID user,UUID member,UUID plan,UUID membership,UUID payment,UUID period){}
 Reply request(String method,String path,String auth,Object body,Map<String,String> headers)throws Exception{
  var b=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+"/api/v1"+path)).timeout(Duration.ofSeconds(20));
  if(auth!=null)b.header("Authorization","Bearer "+auth);headers.forEach(b::header);
  var publisher=body==null?HttpRequest.BodyPublishers.noBody():HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body));
  if(body!=null)b.header("Content-Type","application/json");
  var r=http.send(b.method(method,publisher).build(),HttpResponse.BodyHandlers.ofString());
  @SuppressWarnings("unchecked") Map<String,Object> data=r.body().isBlank()?Map.of():json.readValue(r.body(),Map.class);
  return new Reply(r.statusCode(),data,r.headers());
 }
 Reply api(String m,String p,String auth,Object b)throws Exception{return request(m,p,auth,b,Map.of());}
 UUID id(){var id=UUID.randomUUID();owned.add(id);return id;}
 UUID user(String role){var id=id();jdbc.update("INSERT INTO users(id,email,password_hash,role,status) VALUES(?,?,?,?,'ACTIVE')",id,"review-"+id+"@example.invalid",encoder.encode(password),role);return id;}
 String email(UUID id){return jdbc.queryForObject("SELECT email FROM users WHERE id=?",String.class,id);}
 String login(UUID id)throws Exception{var r=api("POST","/auth/login",null,Map.of("email",email(id),"password",password));assertEquals(200,r.code());return (String)r.body().get("accessToken");}
 @BeforeAll void init()throws Exception{admin=user("ADMIN");token=login(admin);}
 @BeforeEach void resetClock(){clock.time.set(BASE);}
 Fixture member(){
  UUID u=user("MEMBER"),m=id(),p=id(),ms=id(),pay=id(),period=id();
  jdbc.update("INSERT INTO members(id,user_id,full_name) VALUES(?,?,'Synthetic review member')",m,u);
  jdbc.update("INSERT INTO membership_plans(id,name,duration_days,price,status) VALUES(?,'Review plan',31,100,'ACTIVE')",p);
  jdbc.update("INSERT INTO memberships(id,member_id,plan_id,start_date,expiry_date,status) VALUES(?,?,?,'2030-01-01','2030-01-31','ACTIVE')",ms,m,p);
  jdbc.update("INSERT INTO payment_transactions(id,member_id,membership_id,plan_id,amount,status,provider,provider_ref,period_start,period_end) VALUES(?,?,?,?,100,'SUCCESS','COUNTER',?,'2030-01-01','2030-01-31')",pay,m,ms,p,"review-"+pay);
  jdbc.update("INSERT INTO membership_paid_periods(id,member_id,membership_id,plan_id,source,start_date,end_date,amount_snapshot,duration_days_snapshot,currency,payment_transaction_id,plan_name_snapshot) VALUES(?,?,?,?,'INITIAL_COUNTER','2030-01-01','2030-01-31',100,31,'VND',?,'Review plan')",period,m,ms,p,pay);
  return new Fixture(u,m,p,ms,pay,period);
 }
 Map<String,Object> newAccount(String role)throws Exception{
  var r=api("POST","/admin/"+(role.equals("PT")?"personal-trainers":"members"),token,Map.of("email","review-"+UUID.randomUUID()+"@example.invalid","fullName","Review account","phone","0901234567","gender","MALE"));
  assertEquals(201,r.code());return r.body();
 }
 Reply scan(UUID member,UUID request)throws Exception{return request("POST","/kiosk/members/"+member+"/scan",null,null,Map.of("X-Kiosk-Token",System.getenv("PR10_KIOSK_TOKEN"),"X-Request-Id",request.toString()));}
 int count(String table,UUID member){return jdbc.queryForObject("SELECT count(*) FROM "+table+" WHERE member_id=?",Integer.class,member);}
 void waitForLock()throws Exception{
  long end=System.nanoTime()+Duration.ofSeconds(8).toNanos();
  while(System.nanoTime()<end){if(jdbc.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE datname=current_database() AND wait_event_type='Lock' AND query LIKE '%members%'",Integer.class)>0)return;Thread.sleep(20);}
  fail("HTTP request never reached the database lock");
 }
 @Test @Order(1) void adminAccountDetailsCommitAndReadback()throws Exception{
  var a=newAccount("PT");UUID p=UUID.fromString((String)a.get("profileId"));UUID u=UUID.fromString((String)a.get("userId"));
  assertEquals("DISABLED",a.get("status"));assertEquals("0901234567",jdbc.queryForObject("SELECT phone FROM trainer_details WHERE pt_id=?",String.class,p));
  var r=api("PATCH","/admin/accounts/"+u,token,Map.of("email",a.get("email"),"fullName","Updated review","phone","0912345678","gender","FEMALE"));assertEquals(204,r.code());
  var row=jdbc.queryForMap("SELECT p.full_name,d.phone,d.gender FROM personal_trainers p JOIN trainer_details d ON d.pt_id=p.id WHERE p.id=?",p);
  assertEquals("Updated review",row.get("full_name"));assertEquals("FEMALE",row.get("gender"));assertEquals("0912345678",row.get("phone"));
 }
 @Test void memberAccountUpdateValidationAndActiveEmailAreProtected()throws Exception{
  var f=member();String original=email(f.user());
  assertEquals(409,api("PATCH","/admin/accounts/"+f.user(),token,Map.of("email","different@example.invalid","fullName","Changed")).code());
  assertEquals(original,email(f.user()));
  assertEquals(400,api("PATCH","/admin/accounts/"+f.user(),token,Map.of("email",original,"fullName","Valid","phone","../../../x")).code());
  assertEquals(204,api("PATCH","/admin/accounts/"+f.user(),token,Map.of("email",original,"fullName","Updated member","phone","0912345678","gender","FEMALE")).code());
  assertEquals("0912345678",jdbc.queryForObject("SELECT phone FROM members WHERE id=?",String.class,f.member()));
 }
 @Test void lockedAdminAndWrongRoleCannotUsePlanWriters()throws Exception{
  UUID other=user("ADMIN");String t=login(other);var f=member();jdbc.update("UPDATE users SET status='SUSPENDED' WHERE id=?",other);
  assertEquals(401,api("DELETE","/admin/membership-plans/"+f.plan(),t,null).code());
  String memberToken=login(f.user());assertEquals(403,api("PUT","/admin/membership-plans/"+f.plan(),memberToken,Map.of("name","No","durationDays",1,"price",0)).code());
 }
 @Test void passwordChangeAndResetUseOwnedAccountAndOneUseGrant()throws Exception{
  var f=member();String t=login(f.user());
  assertEquals(400,api("POST","/profile/password",t,Map.of("currentPassword","wrong","newPassword","new-synthetic-password")).code());
  assertEquals(200,api("POST","/profile/password",t,Map.of("currentPassword",password,"newPassword","new-synthetic-password")).code());
  assertTrue(encoder.matches("new-synthetic-password",jdbc.queryForObject("SELECT password_hash FROM users WHERE id=?",String.class,f.user())));
  assertEquals(202,api("POST","/auth/password-reset/request-otp",null,Map.of("email",email(f.user()))).code());
  String otp=mail.inbox.remove(email(f.user()));assertNotNull(otp);
  var verified=api("POST","/auth/password-reset/verify-otp",null,Map.of("email",email(f.user()),"otp",otp));assertEquals(200,verified.code());
  String grant=(String)verified.body().get("verificationToken");
  assertEquals(400,api("POST","/auth/password-reset/verify-otp",null,Map.of("email",email(f.user()),"otp",otp)).code());
  assertEquals(200,api("POST","/auth/password-reset/password",null,Map.of("verificationToken",grant,"password","reset-synthetic-password")).code());
  assertEquals(400,api("POST","/auth/password-reset/password",null,Map.of("verificationToken",grant,"password","another-synthetic-password")).code());
  assertEquals(200,api("POST","/auth/login",null,Map.of("email",email(f.user()),"password","reset-synthetic-password")).code());
  assertEquals(0,count("attendance_records",f.member()));
 }
 @Test void pendingAndSuspendedAccountsCannotResetOrLogin()throws Exception{
  var a=newAccount("MEMBER");String email=(String)a.get("email");
  assertEquals(202,api("POST","/auth/password-reset/request-otp",null,Map.of("email",email)).code());assertFalse(mail.inbox.containsKey(email));
  assertEquals(401,api("POST","/auth/login",null,Map.of("email",email,"password",password)).code());
  var f=member();String t=login(f.user());jdbc.update("UPDATE users SET status='SUSPENDED' WHERE id=?",f.user());
  assertEquals(401,api("POST","/profile/password",t,Map.of("currentPassword",password,"newPassword","new-synthetic-password")).code());
  assertEquals(202,api("POST","/auth/password-reset/request-otp",null,Map.of("email",email(f.user()))).code());assertFalse(mail.inbox.containsKey(email(f.user())));
 }
 @Test void avatarValidatesBytesAndDoesNotLeakAnotherMembersPicture()throws Exception{
  var f=member();var other=member();String t=login(f.user()),otherToken=login(other.user());
  var image=new java.awt.image.BufferedImage(4,4,java.awt.image.BufferedImage.TYPE_INT_RGB);var out=new java.io.ByteArrayOutputStream();javax.imageio.ImageIO.write(image,"png",out);
  var base="http://127.0.0.1:"+port+"/api/v1/avatar/me";
  var r=http.send(HttpRequest.newBuilder(URI.create(base)).header("Authorization","Bearer "+t).header("Content-Type","image/png").PUT(HttpRequest.BodyPublishers.ofByteArray(out.toByteArray())).build(),HttpResponse.BodyHandlers.ofByteArray());assertEquals(204,r.statusCode());
  assertEquals(204,api("GET","/avatar/me",otherToken,null).code());
  var loaded=http.send(HttpRequest.newBuilder(URI.create(base)).header("Authorization","Bearer "+t).GET().build(),HttpResponse.BodyHandlers.ofByteArray());assertEquals(200,loaded.statusCode());assertEquals("image/jpeg",loaded.headers().firstValue("Content-Type").orElseThrow());
  var bad=http.send(HttpRequest.newBuilder(URI.create(base)).header("Authorization","Bearer "+t).header("Content-Type","image/png").PUT(HttpRequest.BodyPublishers.ofString("<script>not an image</script>")).build(),HttpResponse.BodyHandlers.ofByteArray());assertEquals(400,bad.statusCode());
  assertEquals(204,api("DELETE","/avatar/me",t,null).code());assertEquals(204,api("GET","/avatar/me",t,null).code());
 }
 @Test void concurrentContactUpdatesPublishOneWholePair()throws Exception{
  var a=newAccount("PT");String path="/admin/accounts/"+a.get("userId");UUID p=UUID.fromString((String)a.get("profileId"));var gate=new CountDownLatch(1);
  try(var pool=Executors.newFixedThreadPool(2)){
   var first=pool.submit(()->{gate.await();return api("PATCH",path,token,Map.of("email",a.get("email"),"fullName","First","phone","0911111111","gender","FEMALE"));});
   var second=pool.submit(()->{gate.await();return api("PATCH",path,token,Map.of("email",a.get("email"),"fullName","Second","phone","0922222222","gender","MALE"));});gate.countDown();assertEquals(204,first.get(15,TimeUnit.SECONDS).code());assertEquals(204,second.get(15,TimeUnit.SECONDS).code());
  }
  var row=jdbc.queryForMap("SELECT p.full_name,d.phone,d.gender FROM personal_trainers p JOIN trainer_details d ON d.pt_id=p.id WHERE p.id=?",p);
  if(row.get("full_name").equals("First")){assertEquals("0911111111",row.get("phone"));assertEquals("FEMALE",row.get("gender"));}else{assertEquals("Second",row.get("full_name"));assertEquals("0922222222",row.get("phone"));assertEquals("MALE",row.get("gender"));}
 }
 @Test void secondContactWriteFailureRollsBackFirstAndCanRetry()throws Exception{
  var a=newAccount("PT");UUID p=UUID.fromString((String)a.get("profileId"));
  jdbc.execute("CREATE FUNCTION review_fail_phone() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.pt_id='"+p+"'::uuid AND NEW.phone='0912345678' THEN RAISE EXCEPTION 'phone injection'; END IF; RETURN NEW; END $$");
  jdbc.execute("CREATE TRIGGER review_fail_phone BEFORE UPDATE ON trainer_details FOR EACH ROW EXECUTE FUNCTION review_fail_phone()");
  var body=Map.of("email",a.get("email"),"fullName","Retried","phone","0912345678","gender","FEMALE");
  try{assertEquals(500,api("PATCH","/admin/accounts/"+a.get("userId"),token,body).code());assertEquals("MALE",jdbc.queryForObject("SELECT gender FROM trainer_details WHERE pt_id=?",String.class,p));}
  finally{jdbc.execute("DROP TRIGGER review_fail_phone ON trainer_details");jdbc.execute("DROP FUNCTION review_fail_phone()");}
  assertEquals(204,api("PATCH","/admin/accounts/"+a.get("userId"),token,body).code());assertEquals("FEMALE",jdbc.queryForObject("SELECT gender FROM trainer_details WHERE pt_id=?",String.class,p));
 }
 @Test void missingAndWrongRolesCannotWrite()throws Exception{
  var f=member();String memberToken=login(f.user());
  assertEquals(401,api("POST","/admin/membership-plans",null,Map.of()).code());
  assertEquals(403,api("POST","/admin/membership-plans",memberToken,Map.of()).code());
  assertEquals(401,api("POST","/kiosk/members/"+f.member()+"/scan",null,null).code());
  assertEquals(403,api("PATCH","/admin/accounts/"+f.user(),memberToken,Map.of("email",email(f.user()),"fullName","No","phone","0901234567")).code());
 }
 @Test void deletePreservesBusinessHistoryAndUnusedAccountCanBeDeleted()throws Exception{
  var f=member();assertEquals(409,api("DELETE","/admin/accounts/"+f.user(),token,null).code());
  assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM users WHERE id=?",Integer.class,f.user()));
  assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM payment_transactions WHERE id=?",Integer.class,f.payment()));
  var a=newAccount("PT");assertEquals(204,api("DELETE","/admin/accounts/"+a.get("userId"),token,null).code());
  assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM trainer_details WHERE pt_id=?",Integer.class,UUID.fromString((String)a.get("profileId"))));
 }
 @Test void planUpdateArchiveAndUnusedDeleteUseRealDatabase()throws Exception{
  var f=member();var update=Map.of("name","Changed catalog","durationDays",15,"price",0);
  assertEquals(200,api("PUT","/admin/membership-plans/"+f.plan(),token,update).code());
  assertEquals(new BigDecimal("100.00"),jdbc.queryForObject("SELECT amount_snapshot FROM membership_paid_periods WHERE id=?",BigDecimal.class,f.period()));
  assertEquals(200,api("DELETE","/admin/membership-plans/"+f.plan(),token,null).code());
  assertEquals("INACTIVE",jdbc.queryForObject("SELECT status FROM membership_plans WHERE id=?",String.class,f.plan()));
  var a=api("POST","/admin/membership-plans",token,Map.of("name","Unused","durationDays",2,"price",0));assertEquals(201,a.code());
  assertEquals(200,api("DELETE","/admin/membership-plans/"+a.body().get("id"),token,null).code());
 }
 @Test void concurrentScansAndReplayCreateOneVisit()throws Exception{
  var f=member();var gate=new CountDownLatch(1);try(var pool=Executors.newFixedThreadPool(2)){
   var a=pool.submit(()->{gate.await();return scan(f.member(),UUID.randomUUID());});var b=pool.submit(()->{gate.await();return scan(f.member(),UUID.randomUUID());});gate.countDown();
   assertEquals(200,a.get(15,TimeUnit.SECONDS).code());assertEquals(200,b.get(15,TimeUnit.SECONDS).code());
  }
  assertEquals(1,count("attendance_records",f.member()));UUID key=UUID.randomUUID();assertEquals(200,scan(f.member(),key).code());
  var replay=scan(f.member(),key);assertEquals("true",replay.headers().firstValue("X-Request-Replayed").orElseThrow());assertEquals(1,count("attendance_records",f.member()));
  var other=member();assertEquals(409,scan(other.member(),key).code());
 }
 @Test void accountChangedWhileWaitingIsDenied()throws Exception{
  var f=member();try(var connection=source.getConnection()){
   connection.setAutoCommit(false);try(var q=connection.prepareStatement("SELECT id FROM members WHERE id=? FOR UPDATE")){q.setObject(1,f.member());q.executeQuery().close();}
   var future=CompletableFuture.supplyAsync(()->{try{return scan(f.member(),UUID.randomUUID());}catch(Exception e){throw new CompletionException(e);}});
   waitForLock();try(var q=connection.prepareStatement("UPDATE users SET status='SUSPENDED' WHERE id=?")){q.setObject(1,f.user());q.executeUpdate();}connection.commit();
   var r=future.get(15,TimeUnit.SECONDS);assertEquals(200,r.code());assertEquals(false,r.body().get("membershipValid"));assertEquals(0,count("attendance_records",f.member()));
  }
 }
 @Test void vietnamExpiryBoundaryUsesClockAfterWait()throws Exception{
  var f=member();try(var c=source.getConnection()){
   c.setAutoCommit(false);try(var q=c.prepareStatement("SELECT id FROM members WHERE id=? FOR UPDATE")){q.setObject(1,f.member());q.executeQuery().close();}
   var future=CompletableFuture.supplyAsync(()->{try{return scan(f.member(),UUID.randomUUID());}catch(Exception e){throw new CompletionException(e);}});waitForLock();
   clock.time.set(Instant.parse("2030-01-31T17:00:00Z"));c.commit();var r=future.get(15,TimeUnit.SECONDS);
   assertEquals(false,r.body().get("membershipValid"));assertEquals("2030-01-31T17:00:00Z",r.headers().firstValue("X-Checked-At").orElseThrow());assertEquals(0,count("attendance_records",f.member()));
  }
 }
 @Test void paidCoverageChangedWhileWaitingIsDenied()throws Exception{
  var f=member();try(var c=source.getConnection()){
   c.setAutoCommit(false);try(var q=c.prepareStatement("SELECT id FROM memberships WHERE id=? FOR UPDATE")){q.setObject(1,f.membership());q.executeQuery().close();}
   var future=CompletableFuture.supplyAsync(()->{try{return scan(f.member(),UUID.randomUUID());}catch(Exception e){throw new CompletionException(e);}});waitForLock();
   try(var q=c.prepareStatement("DELETE FROM membership_paid_periods WHERE id=?")){q.setObject(1,f.period());q.executeUpdate();}c.commit();var r=future.get(15,TimeUnit.SECONDS);
   assertEquals(false,r.body().get("membershipValid"));assertEquals(0,count("attendance_records",f.member()));
  }
 }
 @Test void dedupeStillChecksEligibilityAndBoundaryIsInclusive()throws Exception{
  var f=member();Instant start=BASE.minusSeconds(3600);clock.time.set(start);UUID key=UUID.randomUUID();assertEquals(200,scan(f.member(),key).code());assertEquals(1,count("attendance_records",f.member()));
  clock.time.set(start.plusSeconds(1799));scan(f.member(),UUID.randomUUID());assertEquals(1,count("attendance_records",f.member()));
  clock.time.set(start.plusSeconds(1800));scan(f.member(),UUID.randomUUID());assertEquals(2,count("attendance_records",f.member()));
  jdbc.update("UPDATE users SET status='SUSPENDED' WHERE id=?",f.user());var replay=scan(f.member(),key);assertEquals(false,replay.body().get("membershipValid"));assertEquals(2,count("attendance_records",f.member()));
 }
 @Test void deniedRequestCannotLaterBecomeAnAdmission()throws Exception{
  var f=member();jdbc.update("UPDATE memberships SET status='SUSPENDED' WHERE id=?",f.membership());UUID key=UUID.randomUUID();assertEquals(false,scan(f.member(),key).body().get("membershipValid"));
  jdbc.update("UPDATE memberships SET status='ACTIVE' WHERE id=?",f.membership());assertEquals(false,scan(f.member(),key).body().get("membershipValid"));assertEquals(0,count("attendance_records",f.member()));
 }
 @Test void attendanceAndRequestRollbackTogether()throws Exception{
  var f=member();UUID key=UUID.randomUUID();jdbc.execute("CREATE FUNCTION review_fail_request() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.request_id='"+key+"'::uuid THEN RAISE EXCEPTION 'injected'; END IF; RETURN NEW; END $$");
  jdbc.execute("CREATE TRIGGER review_fail_request BEFORE INSERT ON kiosk_scan_requests FOR EACH ROW EXECUTE FUNCTION review_fail_request()");
  try{assertEquals(500,scan(f.member(),key).code());assertEquals(0,count("attendance_records",f.member()));assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM kiosk_scan_requests WHERE request_id=?",Integer.class,key));}
  finally{jdbc.execute("DROP TRIGGER review_fail_request ON kiosk_scan_requests");jdbc.execute("DROP FUNCTION review_fail_request()");}
  assertEquals(200,scan(f.member(),key).code());assertEquals(1,count("attendance_records",f.member()));
 }
 @Test void trainerContactRollbackDoesNotPublishToFileOrCache()throws Exception{
  var a=newAccount("PT");UUID p=UUID.fromString((String)a.get("profileId"));
  var tx=new TransactionTemplate(manager);assertThrows(IllegalStateException.class,()->tx.execute(s->{
   var store=new TrainerDetails(jdbc,Path.of(System.getenv("PR10_PRIVATE_DIRECTORY"),"empty-phone.properties"),Path.of(System.getenv("PR10_PRIVATE_DIRECTORY"),"empty-gender.properties"));
   store.save(p,"gender","FEMALE");store.save(p,"phone","0912345678");throw new IllegalStateException("after both writes");}));
  assertEquals("MALE",jdbc.queryForObject("SELECT gender FROM trainer_details WHERE pt_id=?",String.class,p));assertEquals("0901234567",jdbc.queryForObject("SELECT phone FROM trainer_details WHERE pt_id=?",String.class,p));
 }
 @Test void failedDeferredCommitPreservesUserAndBothContactFields()throws Exception{
  var a=newAccount("PT");UUID p=UUID.fromString((String)a.get("profileId"));
  jdbc.execute("CREATE FUNCTION review_fail_contact_commit() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.pt_id='"+p+"'::uuid THEN RAISE EXCEPTION 'deferred injection'; END IF; RETURN NEW; END $$");
  jdbc.execute("CREATE CONSTRAINT TRIGGER review_fail_contact_commit AFTER UPDATE ON trainer_details DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION review_fail_contact_commit()");
  try{assertEquals(500,api("PATCH","/admin/accounts/"+a.get("userId"),token,Map.of("email",a.get("email"),"fullName","Must rollback","phone","0912345678","gender","FEMALE")).code());}
  finally{jdbc.execute("DROP TRIGGER review_fail_contact_commit ON trainer_details");jdbc.execute("DROP FUNCTION review_fail_contact_commit()");}
  var row=jdbc.queryForMap("SELECT p.full_name,d.gender,d.phone FROM personal_trainers p JOIN trainer_details d ON d.pt_id=p.id WHERE p.id=?",p);
  assertEquals("Review account",row.get("full_name"));assertEquals("MALE",row.get("gender"));assertEquals("0901234567",row.get("phone"));
 }
 @Test void kioskAndCoreSharePaidCoverageDedupeAndRevokedProfilesNeverAdmit()throws Exception{
  var f=member();UUID profile=id();jdbc.update("INSERT INTO facial_profiles(id,member_id,template_ref,status) VALUES(?,?,'synthetic-protocol-only','ACTIVE')",profile,f.member());
  var adapter=new vn.edu.tdtu.fitcenter.checkin.FaceVerificationAdapter(){
   public boolean enabled(){return true;}public void requireEnabled(){}public Identity verify(UUID capture){return new Identity("MATCHED",profile);}
  };
  var service=new vn.edu.tdtu.fitcenter.checkin.CheckinService(jdbc,json,clock,adapter,new vn.edu.tdtu.fitcenter.renewal.MembershipPeriodService(jdbc,true),manager);
  scan(f.member(),UUID.randomUUID());var r=service.checkin("synthetic-test-only",new vn.edu.tdtu.fitcenter.checkin.CheckinRequest(UUID.randomUUID(),UUID.randomUUID()));
  assertEquals(true,r.get("accessAllowed"));assertEquals(false,r.get("attendanceCreated"));assertEquals(1,count("attendance_records",f.member()));
  jdbc.update("UPDATE facial_profiles SET status='REVOKED',revoked_at=now() WHERE id=?",profile);
  var denied=service.checkin("synthetic-test-only",new vn.edu.tdtu.fitcenter.checkin.CheckinRequest(UUID.randomUUID(),UUID.randomUUID()));assertEquals(false,denied.get("accessAllowed"));assertEquals("FACE_PROFILE_INACTIVE",denied.get("reason"));
  jdbc.update("UPDATE memberships SET status='SUSPENDED' WHERE id=?",f.membership());assertEquals(false,scan(f.member(),UUID.randomUUID()).body().get("membershipValid"));assertEquals(1,count("attendance_records",f.member()));
 }

 @Test void planDeletionRacingCounterSaleNeverDeletesPaidHistory()throws Exception{
  var member=newAccount("MEMBER");UUID m=UUID.fromString((String)member.get("profileId"));
  var plan=api("POST","/admin/membership-plans",token,Map.of("name","Race plan","durationDays",30,"price",0));assertEquals(201,plan.code());UUID p=UUID.fromString((String)plan.body().get("id"));
  var gate=new CountDownLatch(1);Reply activation,removal;
  try(var pool=Executors.newFixedThreadPool(2)){
   var a=pool.submit(()->{gate.await();return request("POST","/admin/members/"+m+"/activate-membership",token,Map.of("planId",p,"amountCollected",0,"receiptRef","race-"+UUID.randomUUID()),Map.of("Idempotency-Key",UUID.randomUUID().toString()));});
   var b=pool.submit(()->{gate.await();return api("DELETE","/admin/membership-plans/"+p,token,null);});gate.countDown();activation=a.get(15,TimeUnit.SECONDS);removal=b.get(15,TimeUnit.SECONDS);
  }
  assertEquals(200,removal.code());assertTrue(Set.of(201,404).contains(activation.code()));
  if(activation.code()==201){assertEquals("INACTIVE",jdbc.queryForObject("SELECT status FROM membership_plans WHERE id=?",String.class,p));assertEquals(1,count("membership_paid_periods",m));assertEquals(1,count("payment_transactions",m));}
  else{assertEquals(0,count("memberships",m));assertEquals(0,count("payment_transactions",m));}
 }
 @Test void planUpdateAndAuditRollbackTogether()throws Exception{
  var f=member();jdbc.execute("CREATE FUNCTION review_fail_plan_audit() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.entity_id='"+f.plan()+"'::uuid AND NEW.action='PLAN_UPDATED' THEN RAISE EXCEPTION 'audit injection'; END IF; RETURN NEW; END $$");
  jdbc.execute("CREATE TRIGGER review_fail_plan_audit BEFORE INSERT ON audit_logs FOR EACH ROW EXECUTE FUNCTION review_fail_plan_audit()");
  try{assertEquals(500,api("PUT","/admin/membership-plans/"+f.plan(),token,Map.of("name","Must roll back","durationDays",1,"price",0)).code());}
  finally{jdbc.execute("DROP TRIGGER review_fail_plan_audit ON audit_logs");jdbc.execute("DROP FUNCTION review_fail_plan_audit()");}
  assertEquals("Review plan",jdbc.queryForObject("SELECT name FROM membership_plans WHERE id=?",String.class,f.plan()));assertEquals(new BigDecimal("100.00"),jdbc.queryForObject("SELECT price FROM membership_plans WHERE id=?",BigDecimal.class,f.plan()));
 }
 @Test void passwordChangeCannotOverwriteAResetThatCommittedWhileItWaited()throws Exception{
  var f=member();String t=login(f.user());String resetHash=encoder.encode("reset-won-password");
  try(var c=source.getConnection()){
   c.setAutoCommit(false);try(var q=c.prepareStatement("SELECT id FROM users WHERE id=? FOR UPDATE")){q.setObject(1,f.user());q.executeQuery().close();}
   var future=CompletableFuture.supplyAsync(()->{try{return api("POST","/profile/password",t,Map.of("currentPassword",password,"newPassword","stale-change-password"));}catch(Exception e){throw new CompletionException(e);}});
   long end=System.nanoTime()+Duration.ofSeconds(8).toNanos();boolean waited=false;while(System.nanoTime()<end){if(jdbc.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE datname=current_database() AND wait_event_type='Lock' AND query LIKE 'UPDATE users SET password_hash%'",Integer.class)>0){waited=true;break;}Thread.sleep(20);}assertTrue(waited,"Password change never reached row lock");
   try(var q=c.prepareStatement("UPDATE users SET password_hash=? WHERE id=?")){q.setString(1,resetHash);q.setObject(2,f.user());q.executeUpdate();}c.commit();
   assertEquals(409,future.get(15,TimeUnit.SECONDS).code());assertEquals(resetHash,jdbc.queryForObject("SELECT password_hash FROM users WHERE id=?",String.class,f.user()));
  }
 }

}
