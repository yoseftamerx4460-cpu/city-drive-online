extends RefCounted

## The run job. One job at a time, and every number a designer would want to
## change lives here, so the same table can move to a server when the online
## mode needs it.

## What one run pays.
## WAITING ON HIS CALL: either the pay rises to meet the car prices, or the car
## prices come down. One number, changed here and nowhere else.
const PAY: = 500

## How long the barman takes to have another run ready, in seconds.
const COOLDOWN_SEC: = 90.0

## How close he has to get to the drop to finish it. In the car or on foot.
const DONE_RADIUS_CAR: = 10.0
const DONE_RADIUS_FOOT: = 5.0

## Where a run can go: a place id. The drop sits on the pavement in front of
## that place's door, the same spot the story marker already uses.
const SPOTS: = ["cafe", "shop", "garage", "apartment", "marchetti"]

## What a car brought back to the bay pays. Same open call as the run pay:
## waiting on his choice between raising pay and cutting car prices.
const CAR_PAY: = 2000

## The two men who hand out work: the barman in the clubhouse, the man in the bay.
const BARMAN: = "barman"
const LIFTMAN: = "liftman"

## A car counts as parked on the pad under this speed.
const BAY_STOP_KMH: = 3.0

## How far from the bay a marked car can be picked from.
const CAR_SEARCH_M: = 420.0
