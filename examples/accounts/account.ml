type account = { balance : int; frozen : bool }

let can_pay price account =
  not account.frozen && 0 <= price && price <= account.balance

let pay price account = { account with balance = account.balance - price }
