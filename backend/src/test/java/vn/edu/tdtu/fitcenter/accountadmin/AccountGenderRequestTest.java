package vn.edu.tdtu.fitcenter.accountadmin;

import jakarta.validation.Validation;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import tools.jackson.databind.json.JsonMapper;
import vn.edu.tdtu.fitcenter.dto.account.AccountCreateRequest;

import java.nio.file.Path;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class AccountGenderRequestTest {
    @TempDir Path directory;

    @Test
    void createReadsAnOptionalGenderAndRejectsOtherWords() {
        var mapper = JsonMapper.builder().build();
        var without = mapper.readValue("{\"email\":\"a@example.test\",\"fullName\":\"A\"}",
                AccountCreateRequest.class);
        var with = mapper.readValue("{\"email\":\"a@example.test\",\"fullName\":\"A\",\"gender\":\"FEMALE\"}",
                AccountCreateRequest.class);
        assertNull(without.gender());
        assertEquals("FEMALE", with.gender());

        try (var factory = Validation.buildDefaultValidatorFactory()) {
            var validator = factory.getValidator();
            assertEquals(0, validator.validate(without).size());
            assertEquals(0, validator.validate(with).size());
            assertEquals(1, validator.validate(
                    new AccountCreateRequest("a@example.test", "A", null, "other")).size());
            assertEquals(1, validator.validate(
                    new AccountAdminController.Update("A", "a@example.test", null, "nam")).size());
        }
    }

    @Test
    void legacyGenderRemainsReadableWithoutWritingFiles(@org.junit.jupiter.api.io.TempDir Path directory) throws Exception {
        var profile=UUID.randomUUID();var file=directory.resolve("genders.properties");
        java.nio.file.Files.writeString(file,profile+"=MALE\n");
        var jdbc=org.mockito.Mockito.mock(org.springframework.jdbc.core.JdbcTemplate.class);
        org.mockito.Mockito.when(jdbc.queryForObject(org.mockito.ArgumentMatchers.anyString(),org.mockito.ArgumentMatchers.eq(Boolean.class))).thenReturn(false);
        var details=new TrainerDetails(jdbc,directory.resolve("phones.properties"),file);
        assertEquals(Optional.of("MALE"),new TrainerGenders(details).find(profile));
        assertEquals(Optional.empty(),new TrainerPhones(details).find(profile));
    }
}
