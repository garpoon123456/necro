class_name BattleTuning
extends Resource
## M01 autobattle feel. The gym's tuning panel edits this instance live;
## BattleSim reads it every tick, so a slider change shows at once.
## The lightning_* group is the necromancer's click attack — it moves to M03's own
## parameter file when the spells mechanic gets its gym.

## PT-20 (#81): sim steps a physics tick — the battle's speed; the clock the player sees is
## sim time / pace (F doubles the steps again)
@export_range(1, 4, 1) var pace := 2
@export_range(0.25, 3.0, 0.05) var speed_mul := 1.0
@export_range(0.1, 3.0, 0.05) var damage_mul := 0.4
@export_range(0.5, 16.0, 0.1) var hp_mul := 5.3
@export_range(0.0, 2.0, 0.05) var separation := 0.8
## how much a unit standing in a fight yields to pushing (1 = as much as a walking one):
## low — crowds flow around fighters instead of shoving clumps across the field (PT-06)
@export_range(0.0, 1.0, 0.05) var planted_push := 0.25
@export_range(4.0, 14.0, 0.5) var melee_reach := 7.0
@export_range(60.0, 200.0, 5.0) var archer_range := 110.0
@export_range(0.0, 3.0, 0.01) var fear_per_death := 0.06
@export_range(10.0, 80.0, 1.0) var fear_radius := 28.0
@export_range(0.0, 1.5, 0.05) var fear_decay := 0.9
## PT-21: the most fear a second the undead's terror around a human adds, however many of them
@export_range(0.05, 3.0, 0.05) var terror_cap := 0.35
## PT-21: a roar or a wail shakes a human once in this many sim seconds, however many roar
@export_range(0.0, 20.0, 0.5) var shaken_time := 6.0
## PT-23: while an elite's general stands, the humans within general_aura of him are braver
@export_range(0.0, 20.0, 0.5) var general_courage := 4.0
@export_range(0.0, 200.0, 5.0) var general_aura := 80.0
@export_range(0.0, 2.0, 0.01) var rout_contagion := 0.04
@export_range(0.5, 2.5, 0.05) var rout_speed_mul := 1.3
## when this share of humans or fewer is still fighting, they all run and the battle ends
@export_range(0.0, 0.5, 0.01) var collapse_share := 0.1
@export_range(1.0, 4.0, 0.1) var charge_bonus := 2.0
@export_range(0.1, 1.5, 0.05) var retarget_period := 0.5
## PT-32 (#148): the ranks keep their line (the user: «все бойцы сбиваются в 1–2 кучи») — a foot
## soldier picks the enemy in front (the sideways distance counts × lateral) and, while farther
## than engage_r from it, walks mostly ahead (sideways steps × lane_keep); closer — straight at
## it. The riders ride as before. 1 / 1 / 0 — the old swarm.
@export_range(1.0, 10.0, 0.5) var lateral := 2.0
@export_range(0.0, 1.0, 0.05) var lane_keep := 0.3
@export_range(0.0, 120.0, 2.0) var engage_r := 40.0
@export_range(0.25, 3.0, 0.05) var undead_count_mul := 1.0
@export_range(0.25, 3.0, 0.05) var human_count_mul := 1.0
## in base-HP units (multiplied by hp_mul): 2 = a militiaman falls to five strikes
@export_range(1.0, 40.0, 1.0) var lightning_damage := 2.0
@export_range(4.0, 40.0, 1.0) var lightning_radius := 10.0
@export_range(0.2, 5.0, 0.1) var lightning_cooldown := 2.5
