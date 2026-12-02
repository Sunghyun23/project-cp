package com.projectcp.api;
import java.util.*;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class PetRulesTest {
    Map<String,Object> camp(String pet) {
        var s=MvpRules.initialState();s.put("phase","prepare");
        PetRules.handle(s,"choose_pet",pet);s.put("phase","free");s.put("place","lake");
        return s;
    }
    @Test void selectionIsWeeklyAndCannotChangeAtCamp() {
        var s=camp("cat");assertEquals("cat",PetRules.active(s));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"choose_pet","dog"));
        s.put("week",2);assertEquals("",PetRules.active(s));s.put("phase","prepare");
        PetRules.handle(s,"choose_pet","dog");assertEquals("dog",PetRules.active(s));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"choose_pet","wolf"));
    }
    @Test void dirtPersistsPerPetAndOnlyActiveCampingTimeCounts() {
        var s=camp("dog");for(int i=0;i<100;i++)PetRules.tick(s,2000);
        assertEquals(180000,PetRules.dirt(s).get("dog"));assertEquals(0,PetRules.dirt(s).get("cat"));
        s.put("phase","settlement");PetRules.tick(s,2000);assertEquals(180000,PetRules.dirt(s).get("dog"));
        s.put("phase","prepare");PetRules.handle(s,"choose_pet","cat");s.put("phase","free");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("cat"));assertEquals(180000,PetRules.dirt(s).get("dog"));
    }
    @Test void washingRequiresPackedKitAndCompletionBeforeCleaning() {
        var s=camp("cat");PetRules.tick(s,2000);MvpRules.owned(s).add("pet_wash_kit");
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
        MvpRules.grid(s,"cargo").put("pet_wash_kit",Map.of("x",0,"y",0));
        PetRules.handle(s,"pet_wash","");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("cat"));assertEquals(4000,s.get("pet_action_remaining_ms"));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
        assertThrows(IllegalArgumentException.class,()->MvpRules.transition(s,"sleep","",Map.of()));
        PetRules.tick(s,2000);PetRules.tick(s,2000);assertEquals(0,PetRules.dirt(s).get("cat"));
        assertTrue(MvpRules.grid(s,"cargo").containsKey("pet_wash_kit"));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
    }
    @Test void interruptedWashNeverCleansAndOldSavesAreSafe() {
        var s=camp("dog");PetRules.tick(s,2000);MvpRules.grid(s,"cargo").put("pet_wash_kit",Map.of());
        PetRules.handle(s,"pet_wash","");s.put("phase","return_pack");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("dog"));assertEquals("",s.get("pet_action"));
        var old=new LinkedHashMap<String,Object>();PetRules.ensure(old);assertEquals("",PetRules.active(old));
    }
}
