package vn.edu.tdtu.fitcenter.accountadmin;
import org.junit.jupiter.api.*;import org.junit.jupiter.api.io.TempDir;import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.postgresql.ds.PGSimpleDataSource;import org.springframework.jdbc.core.JdbcTemplate;import org.springframework.jdbc.datasource.DataSourceTransactionManager;import org.springframework.transaction.support.TransactionTemplate;
import java.nio.file.*;import java.util.*;import static org.junit.jupiter.api.Assertions.*;
/** Frozen PR10 pre-fix implementation plus real PostgreSQL rollback/commit failure. */
@EnabledIfEnvironmentVariable(named="RUN_PR10_POSTGRES_TESTS",matches="true")
class TrainerLegacyFaultPostgresTest {
 @TempDir Path dir;JdbcTemplate jdbc;TransactionTemplate tx;UUID user,pt;
 @BeforeEach void prepare(){
  String url=System.getenv("PR10_DB_URL");var uri=java.net.URI.create(url.substring(5));assertEquals("127.0.0.1",uri.getHost());assertEquals(15451,uri.getPort());assertTrue(uri.getPath().matches("/fitcenter_pr10_[a-f0-9]{12}_history_test"));
  var ds=new PGSimpleDataSource();ds.setURL(url);ds.setUser(System.getenv("DB_USERNAME"));ds.setPassword(System.getenv("DB_PASSWORD"));jdbc=new JdbcTemplate(ds);assertEquals("fitcenter_pr10_app",jdbc.queryForObject("SELECT current_user",String.class));tx=new TransactionTemplate(new DataSourceTransactionManager(ds));
  user=UUID.randomUUID();pt=UUID.randomUUID();jdbc.update("INSERT INTO users(id,email,password_hash,role,status) VALUES(?,?,'synthetic-not-usable','PT','ACTIVE')",user,"legacy-fault-"+user+"@example.invalid");jdbc.update("INSERT INTO personal_trainers(id,user_id,full_name) VALUES(?,?,'Before')",pt,user);
 }
 @AfterEach void cleanup(){jdbc.update("DELETE FROM personal_trainers WHERE id=?",pt);jdbc.update("DELETE FROM users WHERE id=?",user);}
 @Test void failedPhoneWriteRollsBackDatabaseButLegacyGenderWasAlreadyPublished()throws Exception{
  var genders=new LegacyTrainerFile(dir.resolve("genders"));genders.save(pt,"MALE");Path phonePath=dir.resolve("phones");var phones=new LegacyTrainerFile(phonePath);Files.createDirectories(phonePath);Files.writeString(phonePath.resolve("occupied"),"block destination");
  assertThrows(java.io.UncheckedIOException.class,()->tx.execute(s->{jdbc.update("UPDATE personal_trainers SET full_name='After' WHERE id=?",pt);genders.save(pt,"FEMALE");phones.save(pt,"0912345678");return null;}));
  assertEquals("Before",jdbc.queryForObject("SELECT full_name FROM personal_trainers WHERE id=?",String.class,pt));assertEquals(Optional.of("FEMALE"),genders.find(pt));assertEquals(Optional.of("FEMALE"),new LegacyTrainerFile(dir.resolve("genders")).find(pt));
 }
 @Test void failedCommitRollsBackDatabaseButBothLegacyFilesAndMemoryRemainChanged(){
  var genders=new LegacyTrainerFile(dir.resolve("genders"));var phones=new LegacyTrainerFile(dir.resolve("phones"));genders.save(pt,"MALE");phones.save(pt,"0901234567");
  jdbc.execute("CREATE FUNCTION legacy_fail_commit() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.id='"+pt+"'::uuid THEN RAISE EXCEPTION 'legacy commit injection'; END IF; RETURN NEW; END $$");
  jdbc.execute("CREATE CONSTRAINT TRIGGER legacy_fail_commit AFTER UPDATE ON personal_trainers DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION legacy_fail_commit()");
  try{assertThrows(org.springframework.transaction.TransactionException.class,()->tx.execute(s->{jdbc.update("UPDATE personal_trainers SET full_name='After' WHERE id=?",pt);genders.save(pt,"FEMALE");phones.save(pt,"0912345678");return null;}));}
  finally{jdbc.execute("DROP TRIGGER legacy_fail_commit ON personal_trainers");jdbc.execute("DROP FUNCTION legacy_fail_commit()");}
  assertEquals("Before",jdbc.queryForObject("SELECT full_name FROM personal_trainers WHERE id=?",String.class,pt));assertEquals(Optional.of("FEMALE"),genders.find(pt));assertEquals(Optional.of("0912345678"),phones.find(pt));assertEquals(Optional.of("0912345678"),new LegacyTrainerFile(dir.resolve("phones")).find(pt));
 }
}
