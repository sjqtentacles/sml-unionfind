(* unionfind.sml

   Classic disjoint-set forest with union by rank and path compression.

   `t` is a record of two arrays plus a set counter. `parent` holds each
   element's parent (a root points at itself); `rank` is an upper bound on
   each tree's height, used to keep the forest shallow. `union` changes the
   arrays and the counter in place and returns the same record, so `t` is a
   mutable handle; `find` only shortens paths and never alters the partition. *)

structure Unionfind :> UNIONFIND =
struct
  type t = { parent : int array, rank : int array,
             size : int array, count : int ref }

  fun make n =
    if n < 0 then raise Size
    else { parent = Array.tabulate (n, fn i => i),
           rank   = Array.array (n, 0),
           size   = Array.array (n, 1),
           count  = ref n }

  fun copy ({ parent, rank, size, count } : t) : t =
    let fun dup a = Array.tabulate (Array.length a, fn i => Array.sub (a, i))
    in { parent = dup parent, rank = dup rank,
         size = dup size, count = ref (!count) } end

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

  (* Merge, returning whether a merge actually happened. Maintains the [size]
     array on the surviving root. *)
  fun mergeRoots ({ parent, rank, size, count } : t) ra rb =
    if ra = rb then false
    else
      let
        val rka = Array.sub (rank, ra)
        val rkb = Array.sub (rank, rb)
        val sza = Array.sub (size, ra)
        val szb = Array.sub (size, rb)
        val () =
          if rka < rkb
          then (Array.update (parent, ra, rb); Array.update (size, rb, sza + szb))
          else if rka > rkb
          then (Array.update (parent, rb, ra); Array.update (size, ra, sza + szb))
          else (Array.update (parent, rb, ra);
                Array.update (rank, ra, rka + 1);
                Array.update (size, ra, sza + szb))
        val () = count := !count - 1
      in
        true
      end

  fun union (uf as { parent, ... } : t) a b =
    let
      val ra = root (parent, a)
      val rb = root (parent, b)
      val _ = mergeRoots uf ra rb
    in
      uf
    end

  fun unionD (uf as { parent, ... } : t) a b =
    let
      val ra = root (parent, a)
      val rb = root (parent, b)
      val merged = mergeRoots uf ra rb
    in
      (merged, uf)
    end

  fun connected uf a b =
    let
      val (ra, uf1) = find uf a
      val (rb, uf2) = find uf1 b
    in
      (ra = rb, uf2)
    end

  fun count ({ count = c, ... } : t) = !c

  fun length ({ parent, ... } : t) = Array.length parent

  fun size (uf as { parent, size = sz, ... } : t) x =
    let val r = root (parent, x)
    in (Array.sub (sz, r), uf) end

  fun componentOf (uf as { parent, ... } : t) x =
    let
      val n = Array.length parent
      val r = root (parent, x)
      val members =
        List.filter (fn i => root (parent, i) = r)
          (List.tabulate (n, fn i => i))
    in
      (members, uf)
    end

  fun components (uf as { parent, ... } : t) =
    let
      val n = Array.length parent
      val all = List.tabulate (n, fn i => i)
      (* group by root; collect distinct roots in ascending order of smallest
         member by simply walking 0..n-1 and recording the first time we see
         each root. *)
      val seen : int list ref = ref []
      fun rootOf i = root (parent, i)
      val () =
        List.app
          (fn i => let val r = rootOf i
                   in if List.exists (fn s => s = r) (!seen) then ()
                      else seen := !seen @ [r]
                   end)
          all
      val groups =
        List.map
          (fn r => List.filter (fn i => rootOf i = r) all)
          (!seen)
    in
      (groups, uf)
    end
end

(* Generic persistent union-find over an ordered element type, backed by an
   immutable association list of element -> parent (with a separate size list).
   No mutation and Basis-only (no smlnj-lib), so it is portable to MLton and
   Poly/ML alike. Parameterised by a comparison on the element type. *)
functor UnionFindFn (Key : sig
                             type ord_key
                             val compare : ord_key * ord_key -> order
                           end)
        :> UNIONFIND_FN where type elem = Key.ord_key =
struct
  type elem = Key.ord_key

  fun eq (a, b) = Key.compare (a, b) = EQUAL

  (* parent : (elem * elem) list ; size : (elem * int) list keyed by root *)
  type t = { parent : (elem * elem) list, size : (elem * int) list }

  val empty = { parent = [], size = [] } : t

  fun assoc (k, []) = NONE
    | assoc (k, (k', v) :: rest) = if eq (k, k') then SOME v else assoc (k, rest)

  fun upd (k, v, []) = [(k, v)]
    | upd (k, v, (k', v') :: rest) =
        if eq (k, k') then (k', v) :: rest else (k', v') :: upd (k, v, rest)

  fun add (uf as { parent, size } : t) x =
    case assoc (x, parent) of
      SOME _ => uf
    | NONE => { parent = parent @ [(x, x)], size = size @ [(x, 1)] }

  (* A root is stored as its own parent, so answer with the stored key p, not
     with x: Key.compare may equate keys that are spelled differently. *)
  fun rootOf parent x =
    case assoc (x, parent) of
      NONE => raise Subscript
    | SOME p => if eq (p, x) then p else rootOf parent p

  fun find ({ parent, ... } : t) x = rootOf parent x

  fun union uf a b =
    let
      val uf1 = add (add uf a) b
      val { parent, size } = uf1
      val ra = rootOf parent a
      val rb = rootOf parent b
    in
      if eq (ra, rb) then uf1
      else
        let
          val sa = valOf (assoc (ra, size))
          val sb = valOf (assoc (rb, size))
          val (child, keep) = if sa < sb then (ra, rb) else (rb, ra)
        in
          { parent = upd (child, keep, parent),
            size   = upd (keep, sa + sb, size) }
        end
    end

  fun connected ({ parent, ... } : t) a b =
    (case (assoc (a, parent), assoc (b, parent)) of
       (SOME _, SOME _) => eq (rootOf parent a, rootOf parent b)
     | _ => false)

  fun count ({ parent, ... } : t) =
    let
      fun dedup ([], acc) = acc
        | dedup (x :: xs, acc) =
            if List.exists (fn y => eq (x, y)) acc then dedup (xs, acc)
            else dedup (xs, x :: acc)
      val roots = List.map (fn (e, _) => rootOf parent e) parent
    in
      List.length (dedup (roots, []))
    end

  fun members ({ parent, ... } : t) x =
    let val r = rootOf parent x
    in List.foldr (fn ((e, _), acc) => if eq (rootOf parent e, r) then e :: acc else acc) [] parent end
end
