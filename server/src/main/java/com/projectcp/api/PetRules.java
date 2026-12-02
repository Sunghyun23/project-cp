package com.projectcp.api;

import java.util.*;

/** 반려동물 프로토타입: 게임을 실제 진행한 시간만 오염에 반영한다. */
final class PetRules {
    static final Set<String> IDS=Set.of("dog","husky");
    static final Set<String> SUPPLIES=Set.of("pet_wash_kit","pet_food");
    static final int DIRTY_AFTER_MS=180_000, WASH_MS=6_000;
    private PetRules() {}
    @SuppressWarnings("unchecked") static Map<String,Object> dirt(Map<String,Object> s) {
        return (Map<String,Object>)s.get("pet_dirt_ms");
    }
    static void ensure(Map<String,Object> s) {
        s.putIfAbsent("pet_choice","");s.putIfAbsent("pet_choice_week",0);
        // Copy nested profiles so enriching a GET never mutates the stored save.
        var profiles=new LinkedHashMap<String,Object>();
        if(s.get("pet_dirt_ms") instanceof Map<?,?> old) {
            for(var entry:old.entrySet())if(entry.getKey() instanceof String key)profiles.put(key,entry.getValue());
        }
        if(!profiles.containsKey("husky")&&profiles.get("cat") instanceof Number previous)profiles.put("husky",previous.intValue());
        profiles.remove("cat");
        for(String id:IDS)profiles.putIfAbsent(id,0);
        s.put("pet_dirt_ms",profiles);
        if("cat".equals(s.get("pet_choice")))s.put("pet_choice","husky");
        s.putIfAbsent("pet_action","");s.putIfAbsent("pet_action_remaining_ms",0);
        s.putIfAbsent("pet_interaction_seq",0);
    }
    static String active(Map<String,Object> s) {
        String id=(String)s.getOrDefault("pet_choice","");
        return IDS.contains(id)&&Objects.equals(s.get("pet_choice_week"),s.get("week"))?id:"";
    }
    static int value(Map<String,Object> s,String k){return ((Number)s.getOrDefault(k,0)).intValue();}
    static boolean handle(Map<String,Object> s,String command,String choice) {
        if(!Set.of("choose_pet","pet_pet","pet_wash").contains(command))return false;
        ensure(s);String phase=(String)s.get("phase");
        if(command.equals("choose_pet")) {
            MvpRules.need(phase.equals("prepare"),"캠핑 준비 때 반려동물을 선택해 주세요.");
            MvpRules.need(IDS.contains(choice),"시바견 또는 시베리안 허스키를 선택해 주세요.");
            s.put("pet_choice",choice);s.put("pet_choice_week",s.get("week"));
        } else {
            MvpRules.need(phase.equals("free")&&!active(s).isEmpty(),"함께 온 반려동물이 있어야 해요.");
            MvpRules.need(value(s,"pet_action_remaining_ms")==0,"반려동물을 돌보고 있어요.");
            if(command.equals("pet_wash")) {
                MvpRules.need(MvpRules.grid(s,"cargo").containsKey("pet_wash_kit"),"차에 실어 온 반려동물 목욕용품이 필요해요.");
                MvpRules.need(((Number)dirt(s).get(active(s))).intValue()>0,"이미 깨끗해요.");
            }
            s.put("pet_action",command.equals("pet_wash")?"wash":"pet");
            s.put("pet_action_remaining_ms",command.equals("pet_wash")?WASH_MS:2000);
            s.put("pet_interaction_seq",value(s,"pet_interaction_seq")+1);
        }
        return true;
    }
    static void tick(Map<String,Object> s,int elapsed) {
        ensure(s);String id=active(s);String phase=(String)s.get("phase");
        if(id.isEmpty()||!MvpRules.camping(phase)) {s.put("pet_action","");s.put("pet_action_remaining_ms",0);return;}
        String action=(String)s.get("pet_action");int remaining=value(s,"pet_action_remaining_ms");
        if(remaining>0) {
            if(!phase.equals("free")){s.put("pet_action","");s.put("pet_action_remaining_ms",0);return;}
            int next=Math.max(0,remaining-elapsed);s.put("pet_action_remaining_ms",next);
            if(next==0){if(action.equals("wash"))dirt(s).put(id,0);s.put("pet_action","");}
            if(action.equals("wash"))return;
        }
        dirt(s).put(id,Math.min(DIRTY_AFTER_MS,((Number)dirt(s).get(id)).intValue()+elapsed));
    }
}
