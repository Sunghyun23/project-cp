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
        var s=camp("husky");assertEquals("husky",PetRules.active(s));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"choose_pet","dog"));
        s.put("week",2);assertEquals("",PetRules.active(s));s.put("phase","prepare");
        PetRules.handle(s,"choose_pet","dog");assertEquals("dog",PetRules.active(s));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"choose_pet","wolf"));
    }
    @Test void dirtPersistsPerPetAndOnlyActiveCampingTimeCounts() {
        var s=camp("dog");for(int i=0;i<100;i++)PetRules.tick(s,2000);
        assertEquals(180000,PetRules.dirt(s).get("dog"));assertEquals(0,PetRules.dirt(s).get("husky"));
        s.put("phase","settlement");PetRules.tick(s,2000);assertEquals(180000,PetRules.dirt(s).get("dog"));
        s.put("phase","prepare");PetRules.handle(s,"choose_pet","husky");s.put("phase","free");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("husky"));assertEquals(180000,PetRules.dirt(s).get("dog"));
    }
    @Test void washingRequiresPackedKitAndCompletionBeforeCleaning() {
        var s=camp("husky");PetRules.tick(s,2000);MvpRules.owned(s).add("pet_wash_kit");
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
        MvpRules.grid(s,"cargo").put("pet_wash_kit",Map.of("x",0,"y",0));
        PetRules.handle(s,"pet_wash","");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("husky"));assertEquals(4000,s.get("pet_action_remaining_ms"));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
        assertThrows(IllegalArgumentException.class,()->MvpRules.transition(s,"sleep","",Map.of()));
        PetRules.tick(s,2000);PetRules.tick(s,2000);assertEquals(0,PetRules.dirt(s).get("husky"));
        assertTrue(MvpRules.grid(s,"cargo").containsKey("pet_wash_kit"));
        assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"pet_wash",""));
    }
    @Test void interruptedWashNeverCleansAndOldSavesAreSafe() {
        var s=camp("dog");PetRules.tick(s,2000);MvpRules.grid(s,"cargo").put("pet_wash_kit",Map.of());
        PetRules.handle(s,"pet_wash","");s.put("phase","return_pack");PetRules.tick(s,2000);
        assertEquals(2000,PetRules.dirt(s).get("dog"));assertEquals("",s.get("pet_action"));
        var old=new LinkedHashMap<String,Object>();PetRules.ensure(old);assertEquals("",PetRules.active(old));
    }
    @Test void previousCatSaveMigratesWithoutLosingDirtOrInProgressCare() {
        var s=camp("husky");s.put("pet_choice","cat");
        var previous=new LinkedHashMap<String,Object>(Map.of("dog",1200,"cat",73000));
        s.put("pet_dirt_ms",previous);s.put("pet_action","wash");s.put("pet_action_remaining_ms",4000);
        PetRules.ensure(s);
        assertEquals("husky",s.get("pet_choice"));assertEquals(73000,PetRules.dirt(s).get("husky"));
        assertEquals(1200,PetRules.dirt(s).get("dog"));assertEquals(4000,s.get("pet_action_remaining_ms"));
        assertFalse(PetRules.dirt(s).containsKey("cat"));assertTrue(previous.containsKey("cat"));
        PetRules.ensure(s);assertEquals(73000,PetRules.dirt(s).get("husky"));
        s.put("phase","prepare");assertThrows(IllegalArgumentException.class,()->PetRules.handle(s,"choose_pet","cat"));
    }
    @Test void huskyProfileWinsOverLegacyCatAndEnrichmentDoesNotMutateStoredMap() {
        var s=camp("husky");s.put("pet_dirt_ms",new LinkedHashMap<>(Map.of("dog",100,"husky",5000,"cat",90000)));
        s.put("pet_choice","cat");var enriched=CampsiteCatalog.enrich(s);
        assertEquals("husky",enriched.get("pet_choice"));assertEquals("cat",s.get("pet_choice"));
        assertEquals(5000,PetRules.dirt(enriched).get("husky"));assertTrue(PetRules.dirt(s).containsKey("cat"));
    }

}
