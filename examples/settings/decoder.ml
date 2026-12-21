type code = Low | High | Gap | Reserved
type symbol = Bit of bool | Missing | Unknown

let decode = function
  | Low -> Bit false
  | High -> Bit true
  | Gap -> Missing
  | Reserved -> Unknown

let encode = function
  | Bit false -> Low
  | Bit true -> High
  | Missing -> Gap
  | Unknown -> Reserved

let lossless code = encode (decode code) = code

let decode_batch ~jobs ~grain input =
  Aurox.Parallel.init ~jobs ~grain (Iarray.length input)
    (fun i -> decode (Iarray.get input i))

let audit pool ~jobs ~grain input =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length input)
    (fun i -> lossless (Iarray.get input i))
