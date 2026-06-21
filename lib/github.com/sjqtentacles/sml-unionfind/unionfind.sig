(* unionfind.sig

   Disjoint-set (union-find) over the integers 0 .. n-1, implemented with
   union by rank and path compression for near-constant amortised cost.

   The structure value of type `t` owns a small amount of private mutable
   state (the parent/rank arrays) used for path compression. That mutation
   is an internal optimisation only: it never changes which sets exist, so
   the externally observable behaviour is purely functional and identical
   across compilers. `find` and `connected` therefore thread `t` back to the
   caller, making the compression they perform explicit in the API even
   though the same value is returned. *)

signature UNIONFIND =
sig
  type t

  (* `make n` creates n singleton sets {0}, {1}, ..., {n-1}.
     Raises Size if n < 0. *)
  val make : int -> t

  (* `find uf x` returns the representative of x's set, together with uf
     (whose internal parent links may have been compressed). Raises
     Subscript if x is out of range. *)
  val find : t -> int -> int * t

  (* `union uf a b` merges the sets containing a and b. Joining two elements
     already in the same set (including a = b) is a no-op. Raises Subscript
     if a or b is out of range. *)
  val union : t -> int -> int -> t

  (* `connected uf a b` is true iff a and b are in the same set, with uf
     threaded back (path-compressed). Raises Subscript if out of range. *)
  val connected : t -> int -> int -> bool * t

  (* Number of disjoint sets currently present. *)
  val count : t -> int
end
