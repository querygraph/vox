let positive n grain = 0 <= n && 1 <= grain

let chunks n grain = if n = 0 then 0 else 1 + (n - 1) / grain
[@@vox.requires positive]
