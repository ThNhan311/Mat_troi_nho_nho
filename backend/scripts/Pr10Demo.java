import java.nio.file.*;import java.util.*;import java.security.SecureRandom;
import org.postgresql.ds.PGSimpleDataSource;import org.flywaydb.core.Flyway;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
/** One Admin only in newly owned PR10 empty DB. Credentials never printed or tracked. */
public class Pr10Demo {
 public static void main(String[] args)throws Exception{
  Path dir=Path.of(args[0]).toAbsolutePath().normalize();if(!dir.startsWith(Path.of(System.getenv("LOCALAPPDATA"),"Temp").toAbsolutePath().normalize()))throw new IllegalArgumentException("Private directory required");
  Path file=dir.resolve("demo-fixture.properties");if(Files.exists(file))throw new IllegalStateException("Never overwrite/reseed fixture authority");
  String url=System.getenv("PR10_EMPTY_DB_URL");var uri=java.net.URI.create(url.substring(5));
  if(!uri.getPath().matches("/fitcenter_pr10_[a-f0-9]{12}_empty_test")||!"127.0.0.1".equals(uri.getHost())||uri.getPort()!=15451||Runtime.version().feature()!=21)throw new IllegalStateException("Dedicated owned target required");
  var ds=new PGSimpleDataSource();ds.setURL(url);ds.setUser(System.getenv("DB_USERNAME"));ds.setPassword(System.getenv("DB_PASSWORD"));
  try(var c=ds.getConnection();var s=c.createStatement();var r=s.executeQuery("SELECT current_user,(SELECT count(*) FROM pg_tables WHERE schemaname='public')")){
   r.next();if(!"fitcenter_pr10_app".equals(r.getString(1))||r.getInt(2)!=0)throw new IllegalStateException("Public schema must be empty; never reset existing data");
  }
  Flyway.configure().dataSource(ds).locations("classpath:db/migration","classpath:db/activation-rehearsal","classpath:db/membership-rehearsal","classpath:db/member-activation-rehearsal","classpath:db/renewal-rehearsal","classpath:db/checkin-rehearsal","classpath:db/enrollment-rehearsal","classpath:db/profile-rehearsal").outOfOrder(false).cleanDisabled(true).load().migrate();
  byte[] random=new byte[32];new SecureRandom().nextBytes(random);String password=Base64.getUrlEncoder().withoutPadding().encodeToString(random);UUID admin=UUID.randomUUID();String email="review-admin-"+admin+"@example.invalid";
  var f=new Properties();f.setProperty("admin.userId",admin.toString());f.setProperty("admin.email",email);f.setProperty("admin.password",password);f.setProperty("historyDatabase",uri.getPath().substring(1));f.setProperty("seeded","false");
  try(var out=Files.newOutputStream(file,StandardOpenOption.CREATE_NEW)){f.store(out,"PRIVATE PR10 seed authority");}
  try(var c=ds.getConnection();var q=c.prepareStatement("INSERT INTO users(id,email,password_hash,role,status) VALUES(?,?,?,'ADMIN','ACTIVE')")){
   q.setObject(1,admin);q.setString(2,email);q.setString(3,new BCryptPasswordEncoder().encode(password));q.executeUpdate();
  }
  f.setProperty("seeded","true");try(var out=Files.newOutputStream(file)){f.store(out,"PRIVATE PR10 seed authority");}
  System.out.println("New public schema migrated; only synthetic Admin seeded. All business objects must use APIs/UI.");
 }
}
