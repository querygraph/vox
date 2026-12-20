type 'a page = Tile of 'a | Spread of 'a page * 'a page

val fill : 'a -> 'a option page -> 'a option page [@@vox.law]
val complete : 'a option page -> bool
val filled : 'a -> 'a option page -> bool [@@vox.check]
val render : 'a -> 'a option page -> 'a page
