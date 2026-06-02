/// Union-Find (Disjoint Set Union) data structure with path compression
/// and union-by-rank.
///
/// Used by [GroupBuilder] to cluster items that are transitively similar:
///
/// - If A ≈ B and B ≈ C, then `union(A, B)` and `union(B, C)` places
///   A, B, and C into the same group — even if A and C were never
///   directly compared.
///
/// ## Complexity
/// | Operation          | Amortised complexity |
/// |--------------------|----------------------|
/// | `find(x)`          | O(α(n)) ≈ O(1)       |
/// | `union(x, y)`      | O(α(n)) ≈ O(1)       |
/// | `connected(x, y)`  | O(α(n)) ≈ O(1)       |
/// | `getGroups()`      | O(n)                 |
///
/// where α is the inverse Ackermann function — effectively constant
/// for any realistic input size.
///
/// ## Usage
/// ```dart
/// final uf = UnionFind(5);   // Elements 0, 1, 2, 3, 4
/// uf.union(0, 1);
/// uf.union(1, 2);
/// uf.connected(0, 2);        // true  (transitive)
/// uf.connected(0, 3);        // false
/// uf.getGroups();
/// // { 0: [0, 1, 2], 3: [3], 4: [4] }  (roots as keys)
/// ```
class UnionFind {
  // parent[i] = representative of the set containing i
  // Initially each element is its own parent.
  final List<int> _parent;

  // rank[i] = upper bound on the height of the sub-tree rooted at i.
  // Used to keep trees shallow during union-by-rank.
  final List<int> _rank;

  /// Creates a [UnionFind] with [n] elements, indexed `0` to `n − 1`.
  ///
  /// All elements start in their own singleton set.
  UnionFind(int n)
      : _parent = List<int>.generate(n, (i) => i),
        _rank   = List<int>.filled(n, 0);

  // ── Core operations ───────────────────────────────────────────────────────

  /// Find the root representative of the set containing element [x].
  ///
  /// Applies **path compression**: after `find(x)`, every node on the path
  /// from x to the root is updated to point directly to the root.
  int find(int x) {
    assert(
      x >= 0 && x < _parent.length,
      'Index $x out of range [0, ${_parent.length - 1}]',
    );
    if (_parent[x] != x) {
      _parent[x] = find(_parent[x]); // recursive path compression
    }
    return _parent[x];
  }

  /// Merge the sets containing elements [x] and [y].
  ///
  /// Uses **union by rank**: the root with lower rank is attached under
  /// the root with higher rank to keep the tree shallow.
  void union(int x, int y) {
    final rootX = find(x);
    final rootY = find(y);
    if (rootX == rootY) return; // already in same set

    if (_rank[rootX] < _rank[rootY]) {
      _parent[rootX] = rootY;
    } else if (_rank[rootX] > _rank[rootY]) {
      _parent[rootY] = rootX;
    } else {
      _parent[rootY] = rootX;
      _rank[rootX]++;
    }
  }

  /// Returns `true` if [x] and [y] belong to the same set.
  bool connected(int x, int y) => find(x) == find(y);

  // ── Group extraction ──────────────────────────────────────────────────────

  /// Return all groups as a map from root index → list of member indices.
  ///
  /// Every element (0 to n−1) appears in exactly one group.
  /// Singleton groups (size 1) are included.
  ///
  /// ```dart
  /// final groups = uf.getGroups();
  /// groups.forEach((root, members) {
  ///   if (members.length > 1) print('Group: $members');
  /// });
  /// ```
  Map<int, List<int>> getGroups() {
    final groups = <int, List<int>>{};
    for (int i = 0; i < _parent.length; i++) {
      final root = find(i);
      groups.putIfAbsent(root, () => []).add(i);
    }
    return groups;
  }

  /// Return only the groups that contain more than one member
  /// (i.e., actual duplicate clusters).
  Map<int, List<int>> getDuplicateGroups() {
    return Map.fromEntries(
      getGroups().entries.where((e) => e.value.length > 1),
    );
  }

  /// Total number of distinct sets.
  int get setCount {
    final roots = <int>{};
    for (int i = 0; i < _parent.length; i++) {
      roots.add(find(i));
    }
    return roots.length;
  }

  /// Total number of elements.
  int get size => _parent.length;
}
