extends Node














const CAR_MASS: = 1500.0
const CAR_TOP_SPEED: = 41.67
const CAR_PEAK_DRIVE_FORCE: = 4300.0
const CAR_FORCE_FALLOFF: = 1.6
const CAR_BRAKE_G: = 0.8
const CAR_HANDBRAKE_G: = 0.7


const CAR_HANDBRAKE_GRIP_FACTOR: = 0.45
const CAR_BRAKE_RAW: = 0.0
const CAR_HANDBRAKE_RAW: = 2800.0
const CAR_STEER_LOCK_DEG: = 38.0
const CAR_STEER_HIGH_SPEED_DEG: = 9.0
const CAR_STEER_RATE: = 3.2
const CAR_FRONT_GRIP: = 4.5
const CAR_REAR_GRIP: = 4.2
const CAR_SUSPENSION_STIFFNESS: = 35.0
const CAR_SUSPENSION_TRAVEL: = 0.22
const CAR_SUSPENSION_MAX_FORCE: = 40000.0
const CAR_DAMP_COMPRESSION: = 1.2
const CAR_DAMP_RELAXATION: = 2.4
const CAR_ROLL_INFLUENCE: = 0.22
const CAR_ANTI_ROLL: = 9000.0
const CAR_CENTRE_OF_MASS: = Vector3(0.0, -0.22, 0.06)
const CAR_WHEEL_RADIUS: = 0.34
const CAR_WHEEL_REST: = 0.16





const PED_HEIGHT: = 1.83
const PED_RADIUS: = 0.34
const PED_WALK_SPEED: = 1.6
const PED_JOG_SPEED: = 4.2
const PED_SPRINT_SPEED: = 7.5
const PED_ACCEL: = 9.0
const PED_DECEL: = 14.0
const PED_TURN_WALK: = 720.0
const PED_TURN_SPRINT: = 320.0
const PED_JUMP_VELOCITY: = 3.43
const PED_GRAVITY: = 9.81
const PED_STRIDE_WALK: = 0.75
const PED_STRIDE_SPRINT: = 1.55
const PED_ENTER_RANGE: = 3.0


const WORLD_GRAVITY: = 9.81
const WORLD_SEED: = 20261201




const STAT_NAMES: = ["stamina", "strength", "driving", "stealth"]
const STAT_START: = {
	"stamina": 40.0, 
	"strength": 35.0, 
	"driving": 30.0, 
	"stealth": 25.0, 
}
