# Clustering Guide

How `fuzzy_duplicate_detector` groups multiple strings into
duplicate clusters using Union-Find (Disjoint Set Union).

---

## The problem: transitivity

If we find:
- A ≈ B (confidence 0.92)
- B ≈ C (confidence 0.87)

Then A, B, and C should all be in the same group — even if A and C
were never directly compared.

This is the **transitive closure** problem.  `UnionFind` solves it
in nearly O(1) per operation.

---

## UnionFind

**File:** `lib/src/clustering/union_find.dart`
**Class:** `UnionFind`

A Union-Find (Disjoint Set Union) data structure with:
- **Path compression** — `find()` is amortised O(α(n)) ≈ O(1)
- **Union by rank** — keeps trees shallow

### Complexity

| Operation | Amortised |
|-----------|-----------|
| `find(x)` | O(α(n)) ≈ O(1) |
| `union(x, y)` | O(α(n)) ≈ O(1) |
| `connected(x, y)` | O(α(n)) ≈ O(1) |
| `getGroups()` | O(n) |

α is the inverse Ackermann function — effectively constant for any
realistic input size.

### Usage

```dart
final uf = UnionFind(5);   // Elements 0, 1, 2, 3, 4

uf.union(0, 1);
uf.union(1, 2);

uf.connected(0, 2);   // true  (transitive)
uf.connected(0, 3);   // false

uf.getGroups();
// { 0: [0, 1, 2], 3: [3], 4: [4] }

uf.getDuplicateGroups();
// { 0: [0, 1, 2] }   (singletons excluded)

uf.setCount;  // 3
uf.size;      // 5
```

---

## GroupBuilder

**File:** `lib/src/clustering/group_builder.dart`
**Class:** `GroupBuilder`

Builds `DuplicateGroup` objects from a list of strings.

### Two comparison modes

#### Full O(n²) pairwise mode (n < `clusteringThreshold`)

Every pair is compared.  Maximum recall — no duplicates are missed.

#### Soundex-blocked mode (n ≥ `clusteringThreshold`)

Items are bucketed by Soundex code.  Only items in the same bucket
are compared pair-wise.

Complexity drops from O(n²·L) to O(n·L + Σ kᵢ²·L) where kᵢ is the
size of each bucket.

With ~30 distinct Arabic/English Soundex codes, k ≈ n/30, so the
comparison cost becomes ~n²/900 — roughly **30× faster** than naive.

**Trade-off:** Two items that are duplicates but fall in different
Soundex buckets will be missed.  For name deduplication this is
acceptable because Soundex buckets are designed to capture phonetically
similar names.

### Canonical selection

The canonical representative of each group is the **longest member**
(assumed most complete form of the name).

You can override this by post-processing `DuplicateGroup.members`
after calling `FuzzyDedup.find()`.

### Processing flow

```
items[0..n-1]
     │
     ├─ n < clusteringThreshold?
     │    ├─ YES → _fullPairwise()
     │    └─ NO  → _soundexBlocked()
     │
     ▼
UnionFind.union(i, j) for every duplicate pair
     │
     ▼
_buildGroups():
  - DuplicateGroup for each component with ≥ 2 members
  - canonical = longest member
  - pairwiseResults = MatchResults within the group
  - averageConfidence = mean of pairwise confidences
     │
     ▼
sort by averageConfidence descending
```

---

## DuplicateGroup

**File:** `lib/src/core/duplicate_group.dart`

```dart
class DuplicateGroup {
  final List<String>    members;           // all strings in the group
  final String          canonical;         // longest member
  final double          averageConfidence;
  final List<MatchResult> pairwiseResults;

  int    get size;
  String get confidencePercent;
  List<String> get nonCanonicalMembers;
  double get maxConfidence;
  double get minConfidence;
  String toDetailedString();
}
```

### Example output

```
┌─ DuplicateGroup ───────────────────────────────────
│  Canonical        : "محمد علي"
│  Members (3)      : "محمد علي", "محمد عَلي", "M.ALI"
│  Avg Confidence   : 91.8%
│  Max Confidence   : 94.1%
│  Min Confidence   : 88.7%
│  Pairwise results :
│    "محمد علي" ↔ "محمد عَلي"  →  94.1%
│    "محمد علي" ↔ "M.ALI"      →  88.7%
│    "محمد عَلي" ↔ "M.ALI"     →  92.6%
└────────────────────────────────────────────────────
```
