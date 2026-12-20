val compact : 'a option list -> 'a option list [@@vox.law]
val full : 'a option list -> bool [@@vox.check]
val contents : 'a option list -> 'a list
