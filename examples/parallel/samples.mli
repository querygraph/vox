val adjust : int iarray -> int iarray
val monotone : int iarray -> bool iarray [@@vox.check]
val peaks : int iarray -> int iarray -> int iarray
val accept : int iarray -> int iarray
val copy : 'a iarray -> 'a iarray [@@vox.law]
