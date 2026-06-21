(* unionfind.sml

   Classic disjoint-set forest with union by rank and path compression.

   `t` is a record of two arrays plus a set counter. `parent` holds each
   element's parent (a root points at itself); `rank` is an upper bound on
   each tree's height, used to keep the forest shallow. The arrays are
   mutated in place purely as an internal optimisation -- the set partition
   they encode is never altered by `find`, so the API behaves functionally
   and deterministically regardless of compiler. *)

structure Unionfind :> UNIONFIND =
struct
  type t = { parent : int array, rank : int array, count : int ref }

  fun make n =
    if n < 0 then raise Size
    else { parent = Array.tabulate (n, fn i => i),
           rank   = Array.array (n, 0),
           count  = ref n }

  (* Follow parent links to the root of x's tree. *)
  fun root (parent, x) =
    let val p = Array.sub (parent, x)
    in if p = x then x else root (parent, p) end

  fun find (uf as { parent, ... } : t) x =
    let
      val r = root (parent, x)
      (* Point every node on the path from x directly at the root. *)
      fun compress i =
        let val p = Array.sub (parent, i)
        in if p = i then () else (Array.update (parent, i, r); compress p) end
      val () = compress x
    in
      (r, uf)
    end

  fun union (uf as { parent, rank, count } : t) a b =
    let
      val ra = root (parent, a)
      val rb = root (parent, b)
    in
      if ra = rb then uf
      else
        let
          val rka = Array.sub (rank, ra)
          val rkb = Array.sub (rank, rb)
          val () =
            if rka < rkb then Array.update (parent, ra, rb)
            else if rka > rkb then Array.update (parent, rb, ra)
            else (Array.update (parent, rb, ra);
                  Array.update (rank, ra, rka + 1))
          val () = count := !count - 1
        in
          uf
        end
    end

  fun connected uf a b =
    let
      val (ra, uf1) = find uf a
      val (rb, uf2) = find uf1 b
    in
      (ra = rb, uf2)
    end

  fun count ({ count = c, ... } : t) = !c
end
