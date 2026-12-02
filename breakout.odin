package breakout

import "core:math/linalg"
import "core:math/rand"
import rl "vendor:raylib"

// Constants

PLAYER_MAX_LIFES :: 3
LINES_OF_BRICKS :: 5
BRICKS_PER_LINE :: 15

SCREEN_WIDTH :: 1280
SCREEN_HEIGHT :: 1280
SCREEN_SIZE :: 320

MARGIN :: 20

// Types

Player :: struct {
	position:  rl.Vector2,
	direction: [2]f32,
	speed:     f32, // pixels per second
	size:      rl.Vector2,
	lifes:     int,
}

Ball :: struct {
	position:  rl.Vector2,
	direction: [2]f32,
	speed:     f32,
	radius:    f32,
	active:    bool,
}

Brick :: struct {
	position: rl.Vector2,
	size:     rl.Vector2,
	active:   bool,
}

// Global variables

game_over: bool
pause: bool

player: Player
ball: Ball
brick: [LINES_OF_BRICKS][BRICKS_PER_LINE]Brick

init_game :: proc() {
	player.size = {SCREEN_SIZE / 7, 8}
	player.position = {SCREEN_SIZE / 2 - player.size.x / 2, SCREEN_SIZE * 7 / 8}
	player.speed = 400
	player.lifes = PLAYER_MAX_LIFES

	ball.position = {
		player.position.x + player.size.x / 2,
		player.position.y - player.size.y / 2 - ball.radius,
	}
	ball.radius = 3
	ball.speed = 350
	ball.active = false

	brick_side := f32(SCREEN_SIZE - 2 * MARGIN) / BRICKS_PER_LINE

	for i in 0 ..< LINES_OF_BRICKS {
		for j in 0 ..< BRICKS_PER_LINE {
			brick[i][j].position = {f32(j) * brick_side + MARGIN, f32(i) * brick_side + MARGIN}
			brick[i][j].size = {brick_side, brick_side}
			brick[i][j].active = true
		}
	}
}

ball_hit_rect :: proc(r: rl.Rectangle) -> bool {
	if rl.CheckCollisionCircleRec(ball.position, ball.radius, r) {
		collision_normal: [2]f32

		// top
		if ball.position.y < r.y + ball.radius {
			collision_normal += {0, -1}
			ball.position.y = r.y - ball.radius
		}

		// bottom
		if ball.position.y > r.y + r.height - ball.radius {
			collision_normal += {0, 1}
			ball.position.y = r.y + r.height + ball.radius
		}

		// right
		if ball.position.x < r.x + ball.radius {
			collision_normal += {-1, 0}
			ball.position.x = r.x - ball.radius
		}

		// left
		if ball.position.x > r.x + r.width - ball.radius {
			collision_normal += {1, 0}
			ball.position.x = r.x + r.width + ball.radius
		}

		collision_normal = linalg.normalize0(collision_normal)

		ball.direction = linalg.reflect(ball.direction, collision_normal)

		ball.direction = linalg.normalize0(ball.direction)

		return true
	}

	return false
}

update_game :: proc() {
	if !game_over {
		if rl.IsKeyPressed(.P) {
			pause = !pause
		}

		if !pause {
			dt := rl.GetFrameTime()

			// player movement
			player.direction = {0, 0}

			if rl.IsKeyDown(.LEFT) {
				player.direction = {-1, 0}
			}
			if rl.IsKeyDown(.RIGHT) {
				player.direction = {1, 0}
			}

			// player move
			player.position += player.direction * player.speed * dt
			player.position.x = clamp(player.position.x, 0, SCREEN_SIZE - player.size.x)

			// ball launching
			if !ball.active {
				if rl.IsKeyPressed(.SPACE) {
					ball.active = true
					ball.direction = {rand.float32_range(-1, 1), -1}
				}
			}

			if ball.active {
				// ball move
				ball.position += linalg.normalize0(ball.direction) * ball.speed * dt
			} else {
				ball.position = player.position + {player.size.x / 2, -player.size.y - ball.radius}
			}

			// ball collision vs walls
			{
				collision_normal: [2]f32

				// right
				if ball.position.x + ball.radius >= SCREEN_SIZE {
					collision_normal += {-1, 0}
					ball.position.x = SCREEN_SIZE - ball.radius
				}

				// left
				if ball.position.x - ball.radius <= 0 {
					collision_normal += {1, 0}
					ball.position.x = ball.radius
				}

				// top
				if ball.position.y - ball.radius <= 0 {
					collision_normal += {0, 1}
					ball.position.y = ball.radius
				}

				// bottom
				if ball.position.y + ball.radius >= SCREEN_SIZE {
					ball.active = false
					player.lifes -= 1
				}

				collision_normal = linalg.normalize0(collision_normal)

				ball.direction = linalg.reflect(ball.direction, collision_normal)

				ball.direction = linalg.normalize0(ball.direction)
			}

			// ball collision vs player
			ball_hit_rect({player.position.x, player.position.y, player.size.x, player.size.y})

			// ball collision vs bricks
			for i in 0 ..< LINES_OF_BRICKS {
				for j in 0 ..< BRICKS_PER_LINE {
					if brick[i][j].active &&
					   ball_hit_rect(
						   {
							   brick[i][j].position.x,
							   brick[i][j].position.y,
							   brick[i][j].size.x,
							   brick[i][j].size.y,
						   },
					   ) {brick[i][j].active = false}
				}
			}

			// game over
			if player.lifes <= 0 {
				game_over = true
			} else {
				game_over = true

				for i in 0 ..< LINES_OF_BRICKS {
					for j in 0 ..< BRICKS_PER_LINE {
						if brick[i][j].active {
							game_over = false
						}
					}
				}
			}
		}
	} else {
		if rl.IsKeyPressed(.ENTER) {
			init_game()
			game_over = false
		}
	}

}

draw_game :: proc() {
	rl.BeginDrawing()

	rl.ClearBackground(rl.RAYWHITE)

	camera := rl.Camera2D {
		zoom = f32(rl.GetScreenHeight() / SCREEN_SIZE),
	}
	rl.BeginMode2D(camera)

	if !game_over {
		// draw player bar
		rl.DrawRectangleV(player.position, player.size, rl.BLACK)

		// draw ball
		rl.DrawCircleV(ball.position, ball.radius, rl.MAROON)

		// draw bricks
		for i in 0 ..< LINES_OF_BRICKS {
			for j in 0 ..< BRICKS_PER_LINE {
				if brick[i][j].active {
					if (i + j) % 2 == 0 {
						rl.DrawRectangleV(brick[i][j].position, brick[i][j].size, rl.GRAY)
					} else {
						rl.DrawRectangleV(brick[i][j].position, brick[i][j].size, rl.DARKGRAY)
					}
				}
			}
		}

		if pause {
			rl.DrawText(
				"GAME PAUSED",
				SCREEN_SIZE / 2 - rl.MeasureText("GAME PAUSED", 40) / 2,
				SCREEN_SIZE / 2 - 40,
				40,
				rl.BLACK,
			)
		}

	} else {
		rl.DrawText(
			"PRESS [ENTER] TO PLAY AGAIN",
			SCREEN_SIZE / 2 - rl.MeasureText("GAME PAUSED", 40) / 2,
			SCREEN_SIZE / 2 - 20,
			19,
			rl.GRAY,
		)
	}

	rl.EndDrawing()
}

main :: proc() {
	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "breakout game")
	rl.SetTargetFPS(300)

	init_game()

	for !rl.WindowShouldClose() {
		update_game()
		draw_game()
	}
}
