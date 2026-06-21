(* Tests for sml-unionfind: disjoint-set / union-find with union by rank
   and path compression. All checks are deterministic and produce identical
   output under MLton and Poly/ML. *)

structure UnionfindTests =
struct
  open Harness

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
    in
      ()
    end
end
