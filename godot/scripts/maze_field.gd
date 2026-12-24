extends RefCounted

# The solid rim lets the flood visit four neighbours with no scene calls, key
# formatting or bounds checks. Configure on a topology revision, solve per goal.
# Use separate instances for enemies and the bearer's changing Sight/dive routes.
var _terrain := PackedInt32Array()
var _stride := 0
var _offsets: Array[int] = []

func configure(grid: Array, blocked: Dictionary, size: int) -> void:
	_stride = size+2
	_offsets = [-1, 1, -_stride, _stride]
	_terrain.resize(_stride*_stride)
	_terrain.fill(-2)
	for y in range(mini(size,grid.size())):
		var row: String = grid[y]
		var first := (y+1)*_stride+1
		for x in range(mini(size,row.length())):
			if row.unicode_at(x) != 35 and not blocked.has(Vector2i(x,y)):
				_terrain[first+x] = -1

func solve(goals: Array[Vector2i], distances: Dictionary) -> void:
	distances.clear()
	var costs := _terrain.duplicate()
	var queue: Array[int] = []
	for goal in goals:
		if goal.x < 0 or goal.y < 0 or goal.x >= _stride-2 or goal.y >= _stride-2:
			continue
		var seed := (goal.y+1)*_stride+goal.x+1
		if costs[seed] == -1:
			costs[seed] = 0
			queue.append(seed)
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		var cost := costs[index]
		@warning_ignore("integer_division")
		distances[Vector2i(index%_stride-1, index/_stride-1)] = cost
		for shift in _offsets:
			var neighbor := index+shift
			if costs[neighbor] == -1:
				costs[neighbor] = cost+1
				queue.append(neighbor)
