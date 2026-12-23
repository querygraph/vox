open Account

let () =
  let show name account =
    let left = Till.charge 30 account in
    Printf.printf "%s has %d left\n" name left.balance in
  show "Ada" { balance = 100; frozen = false };
  show "Ben" { balance = 20; frozen = false };
  show "Cy" { balance = 100; frozen = true }
