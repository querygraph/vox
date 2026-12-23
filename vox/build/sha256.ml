(* FIPS 180-4. A word is 32 bits in a native integer. Sums don't need clean bits above them, and
   [word] cuts those off before the result is used in any other way. *)
let[@inline] word x = x land 0xffffffff

(* Two copies of a word, so that a shift to the right by less than 32 rotates the lower one. The
   integer has room for 31 bits of the upper copy. *)
let[@inline] twice x = x lor (x lsl 32)

(* The fractional parts of the cube roots of the first 64 primes. *)
let k = [|
  0x428a2f98; 0x71374491; 0xb5c0fbcf; 0xe9b5dba5; 0x3956c25b; 0x59f111f1; 0x923f82a4; 0xab1c5ed5;
  0xd807aa98; 0x12835b01; 0x243185be; 0x550c7dc3; 0x72be5d74; 0x80deb1fe; 0x9bdc06a7; 0xc19bf174;
  0xe49b69c1; 0xefbe4786; 0x0fc19dc6; 0x240ca1cc; 0x2de92c6f; 0x4a7484aa; 0x5cb0a9dc; 0x76f988da;
  0x983e5152; 0xa831c66d; 0xb00327c8; 0xbf597fc7; 0xc6e00bf3; 0xd5a79147; 0x06ca6351; 0x14292967;
  0x27b70a85; 0x2e1b2138; 0x4d2c6dfc; 0x53380d13; 0x650a7354; 0x766a0abb; 0x81c2c92e; 0x92722c85;
  0xa2bfe8a1; 0xa81a664b; 0xc24b8b70; 0xc76c51a3; 0xd192e819; 0xd6990624; 0xf40e3585; 0x106aa070;
  0x19a4c116; 0x1e376c08; 0x2748774c; 0x34b0bcb5; 0x391c0cb3; 0x4ed8aa4a; 0x5b9cca4f; 0x682e6ff3;
  0x748f82ee; 0x78a5636f; 0x84c87814; 0x8cc70208; 0x90befffa; 0xa4506ceb; 0xbef9a3f7; 0xc67178f2 |]

type t = { state : int array; schedule : int array }

(* The same for the square roots of the first eight. *)
let start () =
  { state = [| 0x6a09e667; 0xbb67ae85; 0x3c6ef372; 0xa54ff53a; 0x510e527f; 0x9b05688c; 0x1f83d9ab; 0x5be0cd19 |];
    schedule = Array.make 64 0 }

(* Mix in the 64 bytes at [at]. *)
let block { state; schedule = w } bytes at =
  for i = 0 to 15 do w.(i) <- word (Int32.to_int (Bytes.get_int32_be bytes (at + (4 * i)))) done;
  for i = 16 to 63 do
    let a = w.(i - 15) and b = w.(i - 2) in
    let a' = twice a and b' = twice b in
    let s0 = (a' lsr 7) lxor (a' lsr 18) lxor (a lsr 3) and s1 = (b' lsr 17) lxor (b' lsr 19) lxor (b lsr 10) in
    w.(i) <- word (w.(i - 16) + s0 + w.(i - 7) + s1)
  done;
  let mutable a = state.(0) in
  let mutable b = state.(1) in
  let mutable c = state.(2) in
  let mutable d = state.(3) in
  let mutable e = state.(4) in
  let mutable f = state.(5) in
  let mutable g = state.(6) in
  let mutable h = state.(7) in
  for i = 0 to 63 do
    let a' = twice a and e' = twice e in
    let s1 = (e' lsr 6) lxor (e' lsr 11) lxor (e' lsr 25) and choice = g lxor (e land (f lxor g)) in
    let x = h + s1 + choice + k.(i) + w.(i) in
    let s0 = (a' lsr 2) lxor (a' lsr 13) lxor (a' lsr 22) and majority = (a land b) lor (c land (a lor b)) in
    h <- g; g <- f; f <- e; e <- word (d + x);
    d <- c; c <- b; b <- a; a <- word (x + s0 + majority)
  done;
  let add j x = state.(j) <- word (state.(j) + x) in
  add 0 a; add 1 b; add 2 c; add 3 d; add 4 e; add 5 f; add 6 g; add 7 h

(* [read buffer at length] gives fewer bytes than asked for only at the end, as 0. *)
let digest read =
  let t = start () and buffer = Bytes.create 65536 in
  let blocks upto = for i = 0 to (upto / 64) - 1 do block t buffer (64 * i) done in
  let rec go total filled =
    match read buffer filled (Bytes.length buffer - filled) with
    | 0 ->
      (* A one, zeros, and the length in bits fill the last block. *)
      let last = if filled mod 64 < 56 then (filled / 64) + 1 else (filled / 64) + 2 in
      let last = 64 * last in
      let padded = Bytes.make last '\000' in
      Bytes.blit buffer 0 padded 0 filled;
      Bytes.set padded filled '\x80';
      Bytes.set_int64_be padded (last - 8) (Int64.of_int (8 * total));
      for i = 0 to (last / 64) - 1 do block t padded (64 * i) done
    | n ->
      let filled = filled + n in
      if filled < Bytes.length buffer then go (total + n) filled
      else begin blocks filled; go (total + n) 0 end in
  go 0 0;
  String.concat "" (List.map (Printf.sprintf "%08x") (Array.to_list t.state))

let string s =
  let place = ref 0 in
  digest (fun buffer at length ->
    let n = min length (String.length s - !place) in
    Bytes.blit_string s !place buffer at n;
    place := !place + n;
    n)

let file path = In_channel.with_open_bin path (fun channel -> digest (In_channel.input channel))
