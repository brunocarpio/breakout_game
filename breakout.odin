package breakout

import "core:math/linalg"
import "core:math/rand"
import rl "vendor:raylib"

// Constants

PLAYER_MAX_LIFES :: 3
LINES_OF_BRICKS :: 5
BRICKS_PER_LINE :: 12

SCREEN_WIDTH :: 1280
SCREEN_HEIGHT :: 1280
SCREEN_SIZE :: 320

MARGIN :: 25
LIVES_MARGIN :: 3
LIVES_WIDTH :: 24
LIVES_HEIGHT :: 3

BRICK_SIDE :: f32(SCREEN_SIZE - 2 * MARGIN) / BRICKS_PER_LINE
PLAYER_WIDTH :: SCREEN_SIZE / 7
PLAYER_HEIGHT :: 8

WALL_WIDTH :: 10
WALL_HEIGHT :: 10

BALL_RADIUS :: 4

// Types

Player :: struct {
	rec:       rl.Rectangle,
	direction: [2]f32,
	speed:     f32, // pixels per second
	lives:     int,
}

Ball :: struct {
	position:  rl.Vector2,
	direction: [2]f32,
	speed:     f32,
	radius:    f32,
	active:    bool,
}

Brick :: struct {
	rec:    rl.Rectangle,
	active: bool,
}

// Global variables

game_over: bool
pause: bool

player: Player
ball: Ball
bricks: [LINES_OF_BRICKS][BRICKS_PER_LINE]Brick
active_bricks := LINES_OF_BRICKS * BRICKS_PER_LINE

wall_texture: rl.Texture
bg_texture: rl.Texture
player_texture: rl.Texture
brick_light_texture: rl.Texture
brick_dark_texture: rl.Texture
ball_texture: rl.Texture

ball_hit_rect :: proc(prev_position: [2]f32, r: rl.Rectangle) -> bool {
	if rl.CheckCollisionCircleRec(ball.position, ball.radius, r) {
		collision_normal: [2]f32

		// top
		if prev_position.y - ball.radius < r.y {
			collision_normal += {0, -1}
			ball.position.y = r.y - ball.radius
		}

		// bottom
		if prev_position.y + ball.radius > r.y + r.height {
			collision_normal += {0, 1}
			ball.position.y = r.y + r.height + ball.radius
		}

		// left
		if prev_position.x - ball.radius < r.x {
			collision_normal += {-1, 0}
			ball.position.x = r.x - ball.radius
		}

		// right
		if prev_position.x + ball.radius > r.x + r.width {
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

draw_rec_texture :: proc(texture: rl.Texture, dst: rl.Rectangle) {
	src := rl.Rectangle{0, 0, f32(texture.width), f32(texture.height)}
	rl.DrawTexturePro(texture, src, dst, {0, 0}, 0, rl.WHITE)
}


init_game :: proc() {
	player = {
		rec   = {
			SCREEN_SIZE / 2 - PLAYER_WIDTH / 2,
			SCREEN_SIZE * 7 / 8,
			PLAYER_WIDTH,
			PLAYER_HEIGHT,
		},
		speed = 400,
		lives = PLAYER_MAX_LIFES,
	}

	ball = {
		position = {
			player.rec.x + player.rec.width / 2,
			player.rec.y - player.rec.height / 2 - ball.radius,
		},
		speed    = 350,
		radius   = BALL_RADIUS,
		active   = false,
	}

	for &line, y in bricks {
		for &br, x in line {
			br.rec = {
				f32(x) * BRICK_SIDE + MARGIN,
				f32(y) * BRICK_SIDE + MARGIN,
				BRICK_SIDE,
				BRICK_SIDE,
			}
			br.active = true
		}
	}

	wall_texture = rl.LoadTexture("./textures/mossy_wall.png")
	bg_texture = rl.LoadTexture("./textures/bg_tile.png")
	player_texture = rl.LoadTexture("./textures/paddle.png")
	brick_light_texture = rl.LoadTexture("./textures/brick_light.png")
	brick_dark_texture = rl.LoadTexture("./textures/brick_dark.png")
	ball_texture = rl.LoadTexture("./textures/ball.png")
}

update_game :: proc() {
	if !game_over && !pause {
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

		player.rec.x += player.direction.x * player.speed * dt
		player.rec.x = clamp(player.rec.x, 0, SCREEN_SIZE - WALL_WIDTH - player.rec.width)

		// ball launching

		if !ball.active && rl.IsKeyPressed(.SPACE) {
			ball.active = true
			ball.direction = {rand.float32_range(-0.7, 0.7), -1}
		}

		if !ball.active {
			ball.position =
				{player.rec.x, player.rec.y} +
				{player.rec.width / 2, -player.rec.height - ball.radius}
			return
		}

		prev_ball_position := ball.position

		ball.position += linalg.normalize0(ball.direction) * ball.speed * dt

		// ball collision vs walls

		{
			collision_normal: [2]f32

			// right
			if ball.position.x + ball.radius >= SCREEN_SIZE - WALL_WIDTH {
				collision_normal += {-1, 0}
				ball.position.x = SCREEN_SIZE - WALL_WIDTH - ball.radius
			}

			// left
			if ball.position.x - ball.radius <= WALL_WIDTH {
				collision_normal += {1, 0}
				ball.position.x = ball.radius + WALL_WIDTH
			}

			// top
			if ball.position.y - ball.radius <= WALL_WIDTH {
				collision_normal += {0, 1}
				ball.position.y = ball.radius + WALL_WIDTH
			}

			// bottom
			if ball.position.y + ball.radius >= SCREEN_SIZE {
				ball.active = false
				player.lives -= 1
			}

			collision_normal = linalg.normalize0(collision_normal)

			ball.direction = linalg.reflect(ball.direction, collision_normal)

			ball.direction = linalg.normalize0(ball.direction)
		}

		// ball collision vs player

		ball_hit_rect(prev_ball_position, player.rec)

		// ball collision vs bricks

		for &line in bricks {
			for &br in line {
				if br.active && ball_hit_rect(prev_ball_position, br.rec) {
					br.active = false
					active_bricks -= 1
				}
			}
		}

		// game over

		if player.lives <= 0 || active_bricks <= 0 {
			game_over = true
		}

	}

	if !game_over && rl.IsKeyPressed(.P) {
		pause = !pause
	}

	if game_over && rl.IsKeyPressed(.ENTER) {
		init_game()
		game_over = false
	}

}

draw_game :: proc() {
	rl.BeginDrawing()

	rl.ClearBackground(rl.RAYWHITE)

	camera := rl.Camera2D {
		zoom = f32(rl.GetScreenHeight() / SCREEN_SIZE),
	}
	rl.BeginMode2D(camera)

	// draw background texture
	{
		src := rl.Rectangle{0, 0, f32(bg_texture.width), f32(bg_texture.height)}
		dst := rl.Rectangle{0, 0, SCREEN_SIZE, SCREEN_SIZE}
		rl.DrawTexturePro(bg_texture, src, dst, {0, 0}, 0, rl.WHITE)
	}

	if !game_over {
		// draw player bar

		draw_rec_texture(player_texture, player.rec)

		// draw ball

		draw_rec_texture(
			ball_texture,
			{
				ball.position.x - ball.radius,
				ball.position.y - ball.radius,
				2 * ball.radius,
				2 * ball.radius,
			},
		)

		// draw bricks

		for line, y in bricks {
			for br, x in line {
				if br.active {
					if (x + y) % 2 == 0 {
						draw_rec_texture(brick_light_texture, br.rec)
					} else {
						draw_rec_texture(brick_dark_texture, br.rec)
					}
				}
			}
		}

		// draw player lives

		rl.DrawText("LIVES", MARGIN, SCREEN_SIZE * 14 / 16, 14, rl.LIGHTGRAY)

		// draw top wall

		for i in 0 ..< SCREEN_SIZE / WALL_WIDTH {
			draw_rec_texture(wall_texture, {f32(i * WALL_WIDTH), 0, WALL_WIDTH, WALL_WIDTH})
		}

		// draw side walls

		for i in 0 ..< SCREEN_SIZE / WALL_HEIGHT {
			l_dst := rl.Rectangle{0, f32(WALL_WIDTH + i * WALL_HEIGHT), WALL_WIDTH, WALL_HEIGHT}

			r_dst := rl.Rectangle {
				SCREEN_SIZE - WALL_WIDTH,
				f32(WALL_WIDTH + i * WALL_HEIGHT),
				WALL_WIDTH,
				WALL_HEIGHT,
			}

			draw_rec_texture(wall_texture, l_dst)
			draw_rec_texture(wall_texture, r_dst)
		}

		for x in 0 ..< player.lives {
			rl.DrawRectangleRec(
				{
					f32(MARGIN + (LIVES_MARGIN + LIVES_WIDTH) * x),
					f32(SCREEN_SIZE) * 15 / 16,
					LIVES_WIDTH,
					LIVES_HEIGHT,
				},
				rl.LIGHTGRAY,
			)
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
