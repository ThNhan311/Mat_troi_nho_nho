package vn.edu.tdtu.fitcenter.accountadmin;
import org.springframework.stereotype.Component;
import java.util.Optional;
import java.util.UUID;
@Component
public class TrainerGenders {
    private final TrainerDetails store;
    public TrainerGenders(TrainerDetails store){this.store=store;}
    public Optional<String> find(UUID id){return store.find(id,"gender");}
    public void save(UUID id,String value){store.save(id,"gender",value);}
    public void remove(UUID id){store.remove(id,"gender");}
}
