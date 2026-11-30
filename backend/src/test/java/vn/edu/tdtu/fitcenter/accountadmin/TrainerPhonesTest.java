package vn.edu.tdtu.fitcenter.accountadmin;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.jdbc.core.JdbcTemplate;
import java.nio.file.*;import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
class TrainerPhonesTest {
 @TempDir Path dir;
 @Test void reproducesLegacyHalfPublicationWhenSecondFileFails()throws Exception{
  UUID id=UUID.randomUUID();var genders=new LegacyTrainerFile(dir.resolve("genders.properties"));
  Path blocked=dir.resolve("blocked");Files.createDirectories(blocked);Files.writeString(blocked.resolve("child"),"occupied");
  var phones=new LegacyTrainerFile(dir.resolve("unused"));
  // Make the destination a nonempty directory only after constructing the old store.
  Path phoneFile=dir.resolve("phones.properties");phones=new LegacyTrainerFile(phoneFile);Files.createDirectories(phoneFile);Files.writeString(phoneFile.resolve("child"),"occupied");
  genders.save(id,"FEMALE");var finalPhones=phones;
  assertThrows(java.io.UncheckedIOException.class,()->finalPhones.save(id,"0901234567"));
  assertEquals(Optional.of("FEMALE"),genders.find(id));
  assertEquals(Optional.of("FEMALE"),new LegacyTrainerFile(dir.resolve("genders.properties")).find(id));
 }
 @Test void legacyDataIsReadOnlyAndDatabaseRowWins()throws Exception{
  UUID id=UUID.randomUUID();Path phone=dir.resolve("phones.properties"),gender=dir.resolve("genders.properties");
  Files.writeString(phone,id+"=0901234567\n");Files.writeString(gender,id+"=FEMALE\n");byte[] before=Files.readAllBytes(phone);
  var jdbc=mock(JdbcTemplate.class);when(jdbc.queryForObject(anyString(),eq(Boolean.class))).thenReturn(false);
  var store=new TrainerDetails(jdbc,phone,gender);assertEquals(Optional.of("0901234567"),store.find(id,"phone"));
  assertThrows(vn.edu.tdtu.fitcenter.checkin.CheckinFailure.class,()->store.save(id,"phone","0912345678"));
  assertArrayEquals(before,Files.readAllBytes(phone));
  when(jdbc.queryForObject(anyString(),eq(Boolean.class))).thenReturn(true);
  when(jdbc.queryForList(anyString(),eq(id))).thenReturn(List.of(Map.of("phone","0912345678","gender","MALE")));
  assertEquals(Optional.of("0912345678"),store.find(id,"phone"));assertEquals(Optional.of("MALE"),store.find(id,"gender"));
 }
}
