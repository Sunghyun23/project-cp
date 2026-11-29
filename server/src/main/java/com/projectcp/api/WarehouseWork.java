package com.projectcp.api;

import java.util.*;

/** Rules for the timed warehouse shifts. The board and scores live in the saved office task. */
final class WarehouseWork {
    private WarehouseWork() {}

    static final String STAMP = "stamp";
    static final String SORT = "sort";
    private static final List<String> SHAPES = List.of("circle", "square", "triangle", "star");
    private static final List<Integer> CENTERS = List.of(1550, 3700, 5850, 7850, 9650, 11450,
            13250, 14850, 16050, 17250, 18450, 19550);
    private static final List<String> ITEMS = List.of("book", "mug", "pencil", "scissors", "clipboard", "sock");
    private static final int SORT_BOX_COUNT = 18;
    private static final int HIT_MS = 295;
    private static final int MAX_ATTEMPT_MS = 720;

    static String mode(Map<String, Object> task) {
        return (String)task.getOrDefault("mode", "document");
    }

    static void initialize(Map<String, Object> task, String kind) {
        task.put("mode", kind);
        if (STAMP.equals(kind)) {
            task.put("marks", new LinkedHashMap<String, Integer>());
            task.put("feedback", "상자가 가운데 올 때 같은 모양의 도장을 누르세요.");
        } else if (SORT.equals(kind)) {
            task.put("boxes", initialBoxes(((Number)task.get("case_seed")).longValue()));
            task.put("feedback", "소품을 고르고 빈칸이 있는 박스를 누르세요.");
        }
    }

    private static List<List<String>> initialBoxes(long seed) {
        var items = new ArrayList<String>();
        for (int i = 0; i < ITEMS.size(); i++)
            items.addAll(Collections.nCopies(i < 2 ? 9 : 6, ITEMS.get(i)));
        var random = new Random(seed);
        while (true) {
            Collections.shuffle(items, random);
            var boxes = new ArrayList<List<String>>();
            int cursor = 0;
            for (int i = 0; i < SORT_BOX_COUNT; i++) {
                int count = i == 2 || i == 17 ? 0 : i % 3 == 1 ? 2 : 3;
                var box = new ArrayList<>(items.subList(cursor, cursor + count));
                cursor += count;
                while (box.size() < 3) box.add("");
                boxes.add(box);
            }
            if (boxes.stream().noneMatch(WarehouseWork::sealed)) return boxes;
        }
    }

    private static boolean sealed(List<String> box) {
        return !box.getFirst().isEmpty() && box.getFirst().equals(box.get(1)) && box.getFirst().equals(box.get(2));
    }

    private static String shape(Map<String, Object> task, int index) {
        long seed = ((Number)task.get("case_seed")).longValue();
        return SHAPES.get(new Random(seed + index * 0x9E3779B97F4A7C15L).nextInt(SHAPES.size()));
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Integer> marks(Map<String, Object> task) {
        return (Map<String, Integer>)task.get("marks");
    }

    @SuppressWarnings("unchecked")
    private static List<List<String>> boxes(Map<String, Object> task) {
        return (List<List<String>>)task.get("boxes");
    }

    private static void award(Map<String, Object> task, int score, String feedback) {
        MvpRules.add(task, "index", 1);
        MvpRules.add(task, "earned", score);
        task.put("feedback", feedback);
    }

    static void tick(Map<String, Object> task) {
        if (!STAMP.equals(mode(task))) return;
        int elapsed = DocumentWork.SHIFT_MS - DocumentWork.remaining(task);
        for (int i = 0; i < CENTERS.size(); i++) {
            if (elapsed == DocumentWork.SHIFT_MS || elapsed > CENTERS.get(i) + MAX_ATTEMPT_MS) {
                if (marks(task).putIfAbsent(String.valueOf(i), 1) == null)
                    award(task, 1, "지나간 상자 · +1점");
            }
        }
    }

    static void stamp(Map<String, Object> task, String selected, int index, int offset) {
        checkActive(task, STAMP);
        MvpRules.need(SHAPES.contains(selected) && index >= 0 && index < CENTERS.size(), "도장을 확인해 주세요.");
        String key = String.valueOf(index);
        if (marks(task).containsKey(key)) return;
        int elapsed = Math.min(DocumentWork.SHIFT_MS, DocumentWork.SHIFT_MS - DocumentWork.remaining(task) + offset);
        int distance = Math.abs(elapsed - CENTERS.get(index));
        if (distance > MAX_ATTEMPT_MS) return;
        int score = distance <= HIT_MS && shape(task, index).equals(selected) ? 2 : 1;
        marks(task).put(key, score);
        @SuppressWarnings("unchecked")
        var stamps = (Map<String, String>) task.computeIfAbsent("stamps", ignored -> new LinkedHashMap<String, String>());
        stamps.put(key, selected);
        award(task, score, score == 2 ? "정확한 도장 · +2점" : "도장 처리 · +1점");
    }

    static void move(Map<String, Object> task, int from, int slot, int to, String item) {
        checkActive(task, SORT);
        var board = boxes(task);
        MvpRules.need(from >= 0 && from < board.size() && to >= 0 && to < board.size(), "이동할 박스를 확인해 주세요.");
        var source = board.get(from);
        var target = board.get(to);
        int empty = target.indexOf("");
        if (from == to || sealed(source) || empty < 0 || item.isEmpty() || !source.get(slot).equals(item)) return;
        target.set(empty, item);
        source.set(slot, "");
        if (sealed(target)) award(task, 2, "박스 봉인 · +2점");
    }

    private static void checkActive(Map<String, Object> task, String kind) {
        MvpRules.need(kind.equals(mode(task)) && Boolean.TRUE.equals(task.get("active"))
                && DocumentWork.remaining(task) > 0, "진행 중인 업무를 확인해 주세요.");
    }

    static void enrich(Map<String, Object> result, Map<String, Object> task) {
        if (STAMP.equals(mode(task))) {
            var parcels = new ArrayList<Map<String, Object>>();
            for (int i = 0; i < CENTERS.size(); i++)
                parcels.add(Map.of("id", i, "center_ms", CENTERS.get(i), "shape", shape(task, i)));
            result.put("warehouse_parcels", parcels);
            result.put("warehouse_marks", marks(task));
            result.put("warehouse_stamps", task.getOrDefault("stamps", Map.of()));
        } else if (SORT.equals(mode(task))) {
            result.put("warehouse_boxes", boxes(task));
        }
    }
}
