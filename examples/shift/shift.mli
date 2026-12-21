type 'a job = Desk of 'a * bool | Field of bool * 'a | Vacant

val present : 'a job -> bool
val released : 'a job -> bool [@@vox.requires present]
val ticket : 'a job -> 'a option
val select : 'a job -> 'a option [@@vox.law]
val should_run : 'a job -> bool
val eligible : 'a job -> bool [@@vox.check]
val scan : 'a job list -> 'a option [@@vox.law]
val collect : 'a job list -> 'a list
val first : 'a list -> 'a option
val all : 'a job list -> 'a option
