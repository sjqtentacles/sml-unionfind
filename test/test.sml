(* Tests for sml-unionfind: disjoint-set / union-find with union by rank
   and path compression. All checks are deterministic and produce identical
   output under MLton and Poly/ML. *)

structure UnionfindTests =
struct
  open Harness

  (* A generic instance over int keys for the functor tests. *)
  structure IntUF = UnionFindFn (struct
                                   type ord_key = int
                                   val compare = Int.compare
                                 end)

  structure StrUF = UnionFindFn (struct
                                   type ord_key = string
                                   val compare = String.compare
                                 end)

  (* Keys that compare EQUAL without being the same string. *)
  structure CaseUF = UnionFindFn (struct
                                    type ord_key = string
                                    fun compare (a, b) =
                                      String.compare (String.map Char.toLower a,
                                                      String.map Char.toLower b)
                                  end)

  (* find's representative, discarding the threaded structure. *)
  fun rep uf x = #1 (Unionfind.find uf x)

  (* connected's boolean, discarding the threaded structure. *)
  fun conn uf a b = #1 (Unionfind.connected uf a b)

  fun run () =
    let
      val () = section "make / initial state"
      val uf = Unionfind.make 10
      val () = checkInt "count of 10 singletons" (10, Unionfind.count uf)
      val () = checkBool "0 and 1 start disconnected" (false, conn uf 0 1)
      val () = checkBool "every element is its own rep"
                 (true,
                  List.all (fn i => rep uf i = i) (List.tabulate (10, fn i => i)))

      val () = section "transitive union"
      val uf = Unionfind.union uf 0 1
      val uf = Unionfind.union uf 1 2
      val () = checkBool "0 connected to 2 (transitively)" (true, conn uf 0 2)
      val () = checkBool "0 connected to 1" (true, conn uf 0 1)
      val () = checkBool "0 not connected to 3" (false, conn uf 0 3)
      val () = checkInt "count drops by 2 after 2 unions" (8, Unionfind.count uf)
      val () = checkBool "{0,1,2} share one representative"
                 (true, rep uf 0 = rep uf 1 andalso rep uf 1 = rep uf 2)

      val () = section "self-union is a no-op for count"
      val uf = Unionfind.union uf 0 0
      val () = checkInt "self-union keeps count" (8, Unionfind.count uf)
      val uf = Unionfind.union uf 0 2
      val () = checkInt "union of already-connected keeps count"
                 (8, Unionfind.count uf)

      val () = section "sequence of unions, final component count"
      (* Build three components from 12 singletons:
           A = {0,1,2,3}, B = {4,5,6}, C = {7,8,9,10,11}. *)
      val u = Unionfind.make 12
      val u = Unionfind.union u 0 1
      val u = Unionfind.union u 2 3
      val u = Unionfind.union u 1 3            (* A = {0,1,2,3} *)
      val u = Unionfind.union u 4 5
      val u = Unionfind.union u 5 6            (* B = {4,5,6} *)
      val u = Unionfind.union u 7 8
      val u = Unionfind.union u 9 10
      val u = Unionfind.union u 10 11
      val u = Unionfind.union u 8 11           (* C = {7,8,9,10,11} *)
      val () = checkInt "three disjoint components remain" (3, Unionfind.count u)
      val () = checkBool "0 ~ 3 (same component A)" (true, conn u 0 3)
      val () = checkBool "4 ~ 6 (same component B)" (true, conn u 4 6)
      val () = checkBool "7 ~ 11 (same component C)" (true, conn u 7 11)
      val () = checkBool "3 not ~ 4 (A vs B)" (false, conn u 3 4)
      val () = checkBool "6 not ~ 7 (B vs C)" (false, conn u 6 7)
      val () = checkBool "A members share a representative"
                 (true, rep u 0 = rep u 1
                        andalso rep u 1 = rep u 2
                        andalso rep u 2 = rep u 3)
      val () = checkBool "C members share a representative"
                 (true,
                  List.all (fn i => rep u i = rep u 7) [8, 9, 10, 11])

      val () = section "merging all components"
      val u = Unionfind.union u 3 4            (* A + B *)
      val u = Unionfind.union u 6 7            (* (A+B) + C *)
      val () = checkInt "all 12 in one component" (1, Unionfind.count u)
      val () = checkBool "0 ~ 11 across the whole set" (true, conn u 0 11)

      val () = section "edge cases"
      val () = checkInt "make 1 has one set" (1, Unionfind.count (Unionfind.make 1))
      val () = checkInt "make 0 has zero sets" (0, Unionfind.count (Unionfind.make 0))

      (* ----------------------------------------------------------------- *)
      val () = section "length / size"
      val sz = Unionfind.make 6
      val () = checkInt "length is n" (6, Unionfind.length sz)
      val sz = Unionfind.union sz 0 1
      val sz = Unionfind.union sz 1 2
      val () = checkInt "size of {0,1,2}" (3, #1 (Unionfind.size sz 0))
      val () = checkInt "size of singleton" (1, #1 (Unionfind.size sz 5))
      val () = checkInt "size agrees across members"
                 (3, #1 (Unionfind.size sz 2))
      val () = checkRaises "size out of range raises"
                 (fn () => Unionfind.size sz 99)

      (* ----------------------------------------------------------------- *)
      val () = section "unionD reports merges"
      val ud = Unionfind.make 4
      val (m1, ud) = Unionfind.unionD ud 0 1
      val () = checkBool "first union merges" (true, m1)
      val (m2, ud) = Unionfind.unionD ud 0 1
      val () = checkBool "redundant union does not merge" (false, m2)
      val (m3, ud) = Unionfind.unionD ud 1 1
      val () = checkBool "self union does not merge" (false, m3)
      val (m4, ud) = Unionfind.unionD ud 2 3
      val () = checkBool "disjoint union merges" (true, m4)
      val () = checkInt "unionD keeps count correct" (2, Unionfind.count ud)

      (* ----------------------------------------------------------------- *)
      val () = section "componentOf / components"
      val cu = Unionfind.make 6
      val cu = Unionfind.union cu 0 2
      val cu = Unionfind.union cu 2 4         (* {0,2,4} *)
      val cu = Unionfind.union cu 1 3         (* {1,3} *)
      val () = checkIntList "componentOf 4 ascending" ([0,2,4], #1 (Unionfind.componentOf cu 4))
      val () = checkIntList "componentOf 3" ([1,3], #1 (Unionfind.componentOf cu 3))
      val () = checkIntList "componentOf singleton" ([5], #1 (Unionfind.componentOf cu 5))
      val (groups, _) = Unionfind.components cu
      val () = checkInt "components count" (3, List.length groups)
      val () = checkBool "components include {0,2,4}"
                 (true, List.exists (fn g => g = [0,2,4]) groups)
      val () = checkBool "components include {1,3}"
                 (true, List.exists (fn g => g = [1,3]) groups)
      val () = checkBool "components include {5}"
                 (true, List.exists (fn g => g = [5]) groups)
      val () = checkBool "components partition all elements"
                 (true, List.foldl (fn (g, acc) => acc + List.length g) 0 groups = 6)

      (* ----------------------------------------------------------------- *)
      val () = section "exception paths"
      val () = checkRaises "make negative raises Size" (fn () => Unionfind.make ~1)
      val () = checkRaises "find out of range raises"
                 (fn () => Unionfind.find (Unionfind.make 3) 5)
      val () = checkRaises "union out of range raises"
                 (fn () => Unionfind.union (Unionfind.make 3) 0 7)

      (* ----------------------------------------------------------------- *)
      val () = section "randomized connectivity oracle"
      (* A deterministic LCG drives a sequence of unions; a brute-force
         reference (transitive closure via repeated relaxation) must agree with
         the union-find on every pair. *)
      val () =
        let
          val n = 30
          val seedRef = ref 1
          fun nextRand () =
            let val s = (!seedRef * 75 + 74) mod 65537
            in seedRef := s; s end
          fun randUpTo k = nextRand () mod k

          val edges = List.tabulate (40, fn _ => (randUpTo n, randUpTo n))

          val uf = List.foldl (fn ((a, b), acc) => Unionfind.union acc a b)
                              (Unionfind.make n) edges

          val adj = Array.array (n * n, false)
          fun setAdj (a, b) = (Array.update (adj, a * n + b, true);
                               Array.update (adj, b * n + a, true);
                               Array.update (adj, a * n + a, true);
                               Array.update (adj, b * n + b, true))
          val () = List.app setAdj edges
          val () = Array.modifyi (fn (i, v) => if i div n = i mod n then true else v) adj
          val () =
            let
              fun loopK k =
                if k >= n then ()
                else
                  (let
                     fun loopI i =
                       if i >= n then ()
                       else
                         (let
                            fun loopJ j =
                              if j >= n then ()
                              else
                                (if Array.sub (adj, i * n + k) andalso Array.sub (adj, k * n + j)
                                 then Array.update (adj, i * n + j, true) else ();
                                 loopJ (j + 1))
                          in loopJ 0 end;
                          loopI (i + 1))
                   in loopI 0 end;
                   loopK (k + 1))
            in loopK 0 end

          fun refConnected (a, b) = Array.sub (adj, a * n + b)

          val allAgree =
            List.all
              (fn i =>
                 List.all
                   (fn j => conn uf i j = refConnected (i, j))
                   (List.tabulate (n, fn j => j)))
              (List.tabulate (n, fn i => i))
        in
          checkBool "union-find matches brute-force closure on all pairs"
            (true, allAgree)
        end

      (* ----------------------------------------------------------------- *)
      val () = section "generic UnionFindFn (int)"
      val g = IntUF.empty
      val g = IntUF.union g 10 20
      val g = IntUF.union g 20 30
      val () = checkBool "10 ~ 30 generic" (true, IntUF.connected g 10 30)
      val () = checkBool "10 not ~ 40 generic" (false, IntUF.connected g 10 40)
      val () = checkInt "generic find agrees"
                 (1, if IntUF.find g 10 = IntUF.find g 30 then 1 else 0)
      val () = checkInt "generic count" (1, IntUF.count g)
      val g = IntUF.add g 40
      val () = checkInt "generic count after add" (2, IntUF.count g)
      val () = checkIntList "generic members" ([10,20,30], IntUF.members g 10)
      val () = checkRaises "generic find absent raises" (fn () => IntUF.find IntUF.empty 99)

      (* ----------------------------------------------------------------- *)
      val () = section "generic UnionFindFn (string)"
      val s = StrUF.union (StrUF.union StrUF.empty "a" "b") "b" "c"
      val () = checkBool "a ~ c (string)" (true, StrUF.connected s "a" "c")
      val () = checkBool "a not ~ z (string)" (false, StrUF.connected s "a" "z")
      val () = checkStringList "string members" (["a","b","c"], StrUF.members s "a")

      (* ----------------------------------------------------------------- *)
      val () = section "generic UnionFindFn (case-insensitive string)"
      val c = CaseUF.union (CaseUF.union CaseUF.empty "a" "b") "A" "d"
      val () = checkStringList "one representative however the key is spelled"
                 (["a","a","a","a","a"], List.map (CaseUF.find c) ["a","A","b","B","d"])
      val () = checkInt "one set" (1, CaseUF.count c)
      val () = checkStringList "members keep their first spelling"
                 (["a","b","d"], CaseUF.members c "D")
      val () = checkString "find of a singleton gives the stored key"
                 ("x", CaseUF.find (CaseUF.add CaseUF.empty "x") "X")

      (* ----------------------------------------------------------------- *)
      val () = section "t is a mutable handle; copy is a snapshot"
      val u0 = Unionfind.union (Unionfind.make 4) 2 3
      val snap = Unionfind.copy u0
      val u1 = Unionfind.union u0 0 1
      val () = checkInt "the old handle sees the union" (2, Unionfind.count u0)
      val () = checkBool "the old handle sees the sets" (true, conn u0 0 1)
      val () = checkInt "the copy keeps its count" (3, Unionfind.count snap)
      val () = checkBool "the copy keeps its sets" (false, conn snap 0 1)
      val () = checkBool "the copy has the earlier union" (true, conn snap 2 3)
      val snap' = Unionfind.union snap 1 2
      val () = checkInt "size in the changed copy" (3, #1 (Unionfind.size snap' 1))
      val () = checkBool "a union on the copy does not reach the original"
                 (false, conn u1 1 2)
      val () = checkInt "nor does its size" (2, #1 (Unionfind.size u1 1))
      val () = checkInt "copy of an empty structure" (0, Unionfind.length (Unionfind.copy (Unionfind.make 0)))

      (* ----------------------------------------------------------------- *)
      val () = section "properties (sml-check, seed 0wx1)"
      val seed : Check.seed = 0wx1
      val genN = Check.choose (1, 20)
      fun genOps n = Check.listOf (Check.tuple2 (Check.choose (0, n - 1), Check.choose (0, n - 1)))
      (* A generated case: n elements, a sequence of union ops, and a query
         pair (qa, qb) both in range. *)
      val genCase =
          Check.bind genN (fn n =>
            Check.bind (genOps n) (fn ops =>
              Check.bind (Check.choose (0, n - 1)) (fn qa =>
                Check.map (fn qb => (n, ops, qa, qb)) (Check.choose (0, n - 1)))))
      fun showOps ops =
          "[" ^ String.concatWith ","
                  (List.map (fn (a, b) => "(" ^ Int.toString a ^ "," ^ Int.toString b ^ ")") ops)
          ^ "]"
      fun showCase (n, ops, qa, qb) =
          "n=" ^ Int.toString n ^ " ops=" ^ showOps ops
          ^ " q=(" ^ Int.toString qa ^ "," ^ Int.toString qb ^ ")"
      fun buildUf (n, ops) =
          List.foldl (fn ((a, b), acc) => Unionfind.union acc a b) (Unionfind.make n) ops

      (* A fresh `make n` has every element as its own representative. *)
      val () =
        Harness.check "prop: fresh element is its own representative"
          (case Check.quickCheck
                  (Check.forAll genN (fn n => "n=" ^ Int.toString n)
                     (fn n =>
                        let val uf = Unionfind.make n
                        in List.all (fn i => rep uf i = i) (List.tabulate (n, fn i => i)) end)) of
               Check.Passed _ => true
             | Check.Failed _ => false)

      (* After union a b, find a = find b. *)
      val () =
        Harness.check "prop: after union a b, find a = find b"
          (case Check.quickCheck
                  (Check.forAll genCase showCase
                     (fn (n, ops, qa, qb) =>
                        let
                          val uf0 = buildUf (n, ops)
                          val uf1 = Unionfind.union uf0 qa qb
                        in rep uf1 qa = rep uf1 qb end)) of
               Check.Passed _ => true
             | Check.Failed _ => false)

      (* find is idempotent: find (find x) = find x. *)
      val () =
        Harness.check "prop: find is idempotent"
          (case Check.quickCheck
                  (Check.forAll genCase showCase
                     (fn (n, ops, qa, _) =>
                        let
                          val uf = buildUf (n, ops)
                          val (r1, uf1) = Unionfind.find uf qa
                          val (r2, _) = Unionfind.find uf1 r1
                        in r1 = r2 end)) of
               Check.Passed _ => true
             | Check.Failed _ => false)

      (* connected agrees with representative equality. *)
      val () =
        Harness.check "prop: connected agrees with representative equality"
          (case Check.quickCheck
                  (Check.forAll genCase showCase
                     (fn (n, ops, qa, qb) =>
                        let
                          val uf = buildUf (n, ops)
                          val (c, uf1) = Unionfind.connected uf qa qb
                        in c = (rep uf1 qa = rep uf1 qb) end)) of
               Check.Passed _ => true
             | Check.Failed _ => false)

      (* An element is always a member of its own componentOf listing. *)
      val () =
        Harness.check "prop: componentOf x always contains x"
          (case Check.quickCheck
                  (Check.forAll genCase showCase
                     (fn (n, ops, qa, _) =>
                        let
                          val uf = buildUf (n, ops)
                          val (comp, _) = Unionfind.componentOf uf qa
                        in List.exists (fn i => i = qa) comp end)) of
               Check.Passed _ => true
             | Check.Failed _ => false)
    in
      ()
    end
end
