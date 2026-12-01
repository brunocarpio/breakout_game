package breakout

import "core:math"
import "core:math/linalg"
import rl "vendor:raylib"

LINES_OF_BRICKS :: 5
BRICKS_PER_LINE :: 10

SCREEN_SIZE :: 320
PADDLE_WIDTH :: 50
PADDLE_HEIGHT :: 6
PADDLE_POS_Y :: 260
PADDLE_SPEED :: 200

paddle_pos_x: f32

BALL_SPEED :: 260
BALL_RADIUS :: 4
BALL_START_Y :: 160

ball_pos: rl.Vector2
ball_dir: rl.Vector2

started: bool

TOP_LEFT_CORNER :: rl.Vector2{0, 0}
TOP_RIGHT_CORNER :: rl.Vector2{SCREEN_SIZE, 0}
BOTTOM_LEFT_CORNER :: rl.Vector2{0, SCREEN_SIZE}
BOTTOM_RIGHT_CORNER :: rl.Vector2{SCREEN_SIZE, SCREEN_SIZE}

restart :: proc() {
	paddle_pos_x = SCREEN_SIZE / 2 - PADDLE_WIDTH / 2
	ball_pos = {SCREEN_SIZE / 2, BALL_START_Y}
	started = false
}

main :: proc() {
	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(1280, 1280, "breakout")
	rl.SetTargetFPS(500)

	restart()

	for !rl.WindowShouldClose() {
		// LOGIC
		dt: f32
		if !started {
			ball_pos = {
				SCREEN_SIZE / 2 + f32(math.cos(rl.GetTime())) * SCREEN_SIZE / 2.5,
				BALL_START_Y,
			}
			if rl.IsKeyPressed(.SPACE) {
				paddle_middle := rl.Vector2{paddle_pos_x + PADDLE_WIDTH / 2, PADDLE_POS_Y}
				ball_to_paddle := paddle_middle - ball_pos
				ball_dir = linalg.normalize0(ball_to_paddle)
				started = true
			}
		} else {
			dt = rl.GetFrameTime()
		}

		previous_ball_pos := ball_pos
		ball_pos += linalg.normalize0(ball_dir) * BALL_SPEED * dt
		paddle_move_speed: f32

		if rl.IsKeyDown(.LEFT) {
			paddle_move_speed -= PADDLE_SPEED
		}
		if rl.IsKeyDown(.RIGHT) {
			paddle_move_speed += PADDLE_SPEED
		}

		paddle_pos_x += paddle_move_speed * dt
		paddle_pos_x = clamp(paddle_pos_x, 0, SCREEN_SIZE - PADDLE_WIDTH)

		paddle_rect := rl.Rectangle{paddle_pos_x, PADDLE_POS_Y, PADDLE_WIDTH, PADDLE_HEIGHT}

		// collision ball to paddle
		if rl.CheckCollisionCircleRec(ball_pos, BALL_RADIUS, paddle_rect) {
			collision_normal: rl.Vector2

			if previous_ball_pos.y < paddle_rect.y + PADDLE_HEIGHT {
				collision_normal += {0, -1}
				ball_pos.y = paddle_rect.y - BALL_RADIUS
			}
			if previous_ball_pos.y > paddle_rect.y + PADDLE_HEIGHT {
				collision_normal += {0, 1}
				ball_pos.y = paddle_rect.y + PADDLE_HEIGHT + BALL_RADIUS
			}
			if previous_ball_pos.x < paddle_rect.x {
				collision_normal += {-1, 0}
			}
			if previous_ball_pos.x > paddle_rect.x + paddle_rect.width {
				collision_normal += {1, 0}
			}
			ball_dir = linalg.reflect(ball_dir, collision_normal)
		}

		// collision right
		if rl.CheckCollisionCircleLine(
			ball_pos,
			BALL_RADIUS,
			TOP_RIGHT_CORNER,
			BOTTOM_RIGHT_CORNER,
		) {
			collision_normal: rl.Vector2 = {-1, 0}
			ball_dir = linalg.reflect(ball_dir, collision_normal)
		}

		// collision left
		if rl.CheckCollisionCircleLine(
			ball_pos,
			BALL_RADIUS,
			TOP_LEFT_CORNER,
			BOTTOM_LEFT_CORNER,
		) {
			collision_normal: rl.Vector2 = {1, 0}
			ball_dir = linalg.reflect(ball_dir, collision_normal)
		}

		// collision top
		if rl.CheckCollisionCircleLine(ball_pos, BALL_RADIUS, TOP_LEFT_CORNER, TOP_RIGHT_CORNER) {
			collision_normal: rl.Vector2 = {0, -1}
			ball_dir = linalg.reflect(ball_dir, collision_normal)
		}

		// collision bottom
		if rl.CheckCollisionCircleLine(
			ball_pos,
			BALL_RADIUS,
			BOTTOM_LEFT_CORNER,
			BOTTOM_RIGHT_CORNER,
		) {
			restart()
		}

		// DRAW
		rl.BeginDrawing()
		rl.ClearBackground({150, 190, 220, 255})

		camera := rl.Camera2D {
			zoom = f32(rl.GetScreenHeight() / SCREEN_SIZE),
		}

		rl.BeginMode2D(camera)
		rl.DrawRectangleRec(paddle_rect, {50, 150, 90, 255})
		rl.DrawCircleV(ball_pos, BALL_RADIUS, {200, 90, 20, 255})
		rl.EndMode2D()

		rl.EndDrawing()
	}

	rl.CloseWindow()
}
