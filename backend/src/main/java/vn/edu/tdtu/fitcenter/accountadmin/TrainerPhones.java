package vn.edu.tdtu.fitcenter.accountadmin;
import org.springframework.stereotype.Component;
import java.util.Optional;
import java.util.UUID;
@Component
public class TrainerPhones {
    private final TrainerDetails store;
    public TrainerPhones(TrainerDetails store){this.store=store;}
    public Optional<String> find(UUID id){return store.find(id,"phone");}
    public void save(UUID id,String value){store.save(id,"phone",value);}
    public void remove(UUID id){store.remove(id,"phone");}
}
