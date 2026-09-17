extends RefCounted

# 피드백28 A1/B2/B3(2026-09-17): HUD 장애물(기력구슬·활주구슬·초식구슬·아이템 슬롯·스킬카드 = 사각/원)을 벽처럼 보는
# 공용 기하. 반지름 radius 의 원이 장애물과 겹치면 가장 얕은 축으로 밀어내고, 그 축으로 들어가는 속도만 뒤집는다
# (restitution 배). 팽이(A1)·무혼 드랍(B2, 통통 = 감쇠 반사)·아이템 드랍(B3, 벽과 같은 완전 반사)이 함께 쓴다.
# 760 레거시는 장애물 목록이 비어 있어 무변. 반환 = {"pos", "vel", "obstacle_id"(""=접촉 없음), "normal"}.


static func reflect(pos: Vector2, vel: Vector2, radius: float, obstacles: Array, restitution: float = 1.0) -> Dictionary:
	for obstacle in obstacles:
		if not (obstacle is Dictionary):
			continue
		var normal := Vector2.ZERO
		var depth := 0.0
		if str(obstacle.get("shape", "")) == "circle":
			var center: Vector2 = obstacle.get("center", Vector2.INF)
			var reach: float = float(obstacle.get("radius", 0.0)) + radius
			if center == Vector2.INF or reach <= 0.0:
				continue
			var offset := pos - center
			var distance := offset.length()
			if distance >= reach:
				continue
			normal = offset.normalized() if distance > 0.001 else Vector2.UP
			depth = reach - distance
		else:
			var rect: Rect2 = obstacle.get("rect", Rect2())
			if not rect.has_area():
				continue
			var expanded := rect.grow(radius)
			if not expanded.has_point(pos):
				continue
			depth = pos.x - expanded.position.x
			normal = Vector2.LEFT
			var candidate := expanded.end.x - pos.x
			if candidate < depth:
				depth = candidate
				normal = Vector2.RIGHT
			candidate = pos.y - expanded.position.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.UP
			candidate = expanded.end.y - pos.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.DOWN
		pos += normal * depth
		var into := vel.dot(normal)
		if into < 0.0:
			vel -= (1.0 + restitution) * into * normal
		return {"pos": pos, "vel": vel, "obstacle_id": str(obstacle.get("id", "hud")), "normal": normal}
	return {"pos": pos, "vel": vel, "obstacle_id": "", "normal": Vector2.ZERO}
