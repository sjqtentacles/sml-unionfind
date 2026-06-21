(* demo.sml -- grid percolation via union-find.

   We open a square of cells from a fixed pseudo-random pattern (a small
   deterministic LCG -- no clock, no Random, so the output is identical on
   every run and every compiler), then use Unionfind to decide whether the
   open cells form a path from the top row to the bottom row.

   Two virtual nodes anchor the test: a "top" node joined to every open cell
   in the first row, and a "bottom" node joined to every open cell in the
   last row. The system percolates iff those two virtual nodes end up in the
   same set. Cells reachable from the top ("full") are drawn differently so
   you can see the percolating cluster.

   Legend:  #  closed      .  open (not connected to the top)
            ~  open and connected to the top (a "full" cell)

   This demo is intentionally dependency-free. A richer PNG rendering could
   be added later (e.g. via an image library); for now the grid is ASCII. *)

val n = 15                       (* grid is n x n *)

(* Deterministic linear congruential generator (glibc constants). *)
local
  val seed = ref 0w20260621
in
  fun nextRand () =
    let
      val s = Word.* (!seed, 0w1103515245) + 0w12345
      val s = Word.andb (s, 0wx7FFFFFFF)
    in
      seed := s; s
    end
  (* true with probability ~ pctOpen/100 *)
  fun isOpenCell pctOpen =
    Word.toInt (Word.mod (nextRand (), 0w100)) < pctOpen
end

fun id (r, c) = r * n + c
val topNode = n * n
val botNode = n * n + 1

fun build () =
  let
    (* open.(i) = true if cell i is open *)
    val openArr = Array.array (n * n, false)
    val () =
      Array.modifyi (fn (_, _) => isOpenCell 60) openArr

    val uf = ref (Unionfind.make (n * n + 2))
    fun unite a b = uf := Unionfind.union (!uf) a b
    fun opened i = Array.sub (openArr, i)

    (* Join each open cell to its open orthogonal neighbours, and the top /
       bottom rows to the virtual anchor nodes. *)
    fun visit r c =
      let
        val i = id (r, c)
      in
        if not (opened i) then ()
        else
          ( if r = 0 then unite i topNode else ()
          ; if r = n - 1 then unite i botNode else ()
          ; if r > 0 andalso opened (id (r - 1, c)) then unite i (id (r - 1, c)) else ()
          ; if c > 0 andalso opened (id (r, c - 1)) then unite i (id (r, c - 1)) else () )
      end

    fun rows r =
      if r >= n then ()
      else
        let
          fun cols c = if c >= n then () else (visit r c; cols (c + 1))
        in
          cols 0; rows (r + 1)
        end
    val () = rows 0
  in
    (openArr, uf)
  end

fun render (openArr, uf) =
  let
    (* Classify each cell; thread the (path-compressed) structure back. *)
    fun cellChar r c =
      let
        val i = id (r, c)
      in
        if not (Array.sub (openArr, i)) then #"#"
        else
          let
            val (conn, u) = Unionfind.connected (!uf) i topNode
            val () = uf := u
          in
            if conn then #"~" else #"."
          end
      end
    fun line r =
      String.implode (List.tabulate (n, fn c => cellChar r c))
    val () = List.app (fn r => print (line r ^ "\n")) (List.tabulate (n, fn r => r))
    val (percolates, u) = Unionfind.connected (!uf) topNode botNode
    val () = uf := u
  in
    print ("\n" ^ Int.toString n ^ "x" ^ Int.toString n
           ^ " grid, " ^ Int.toString (Unionfind.count (!uf))
           ^ " disjoint clusters (incl. virtual nodes).\n");
    print ("Percolates (top connects to bottom): "
           ^ (if percolates then "YES" else "no") ^ "\n")
  end

val () =
  ( print "Grid percolation demo (union by rank + path compression)\n\n"
  ; render (build ()) )
