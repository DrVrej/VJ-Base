/*-----------------------------------------------
	*** Copyright (c) 2012-2026 by DrVrej, All rights reserved. ***
	No parts of this code or any of its contents may be reproduced, copied, modified or adapted,
	without the prior written consent of the author, unless otherwise indicated for stand-alone materials.
-----------------------------------------------*/
local CurTime = CurTime
local IsValid = IsValid
local tonumber = tonumber
local string_sub = string.sub
local table_remove = table.remove

local vj_npc_wep_ply_pickup = GetConVar("vj_npc_wep_ply_pickup")

local metaEntity = FindMetaTable("Entity")
local fGetTable = metaEntity.GetTable
local fGetClass = metaEntity.GetClass

local entInfos = {
	-- Resistance
	npc_citizen = {relClass = "CLASS_PLAYER_ALLY", func = function(ent)
		if ent:HasSpawnFlags(SF_CITIZEN_MEDIC) then -- Medic rebels
			ent.IsMedic = true
		end
		if ent:GetKeyValues().hostile == 1 then -- Enemy / Combine Rebels
			return "CLASS_COMBINE"
		end
	end},
	npc_vortigaunt = {relClass = "CLASS_PLAYER_ALLY"},
	npc_monk = {relClass = "CLASS_PLAYER_ALLY"},
	npc_dog = {relClass = "CLASS_PLAYER_ALLY"},
	npc_barney = {relClass = "CLASS_PLAYER_ALLY"},
	npc_alyx = {relClass = "CLASS_PLAYER_ALLY"},
	npc_magnusson = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	npc_mossman = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	npc_kleiner = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	npc_fisherman = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	npc_eli = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	monster_barney = {relClass = "CLASS_PLAYER_ALLY"},
	monster_scientist = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	monster_sitting_scientist = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end},
	npc_human_security = {relClass = "CLASS_PLAYER_ALLY"}, -- BM
	npc_human_scientist = {relClass = "CLASS_PLAYER_ALLY", func = function(ent) ent.VJ_ID_Civilian = true end}, -- BM
	
	-- Combine
	npc_breen = {relClass = "CLASS_COMBINE"},
	npc_combine_s = {relClass = "CLASS_COMBINE"},
	npc_sniper = {relClass = "CLASS_COMBINE"},
	npc_metropolice = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Police = true end},
	npc_stalker = {relClass = "CLASS_COMBINE"},
	npc_strider = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Boss = true end},
	npc_hunter = {relClass = "CLASS_COMBINE"},
	npc_cscanner = {relClass = "CLASS_COMBINE", func = function(ent) ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_clawscanner = {relClass = "CLASS_COMBINE", func = function(ent) ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_manhack = {relClass = "CLASS_COMBINE", func = function(ent)
		ent.MovementType = VJ_MOVETYPE_AERIAL
		if ent:HasSpawnFlags(2097152) then -- Hacked manhack (SF_MANHACK_HACKED)
			return "CLASS_PLAYER_ALLY"
		end
	end},
	npc_apcdriver = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Boss = true end},
	npc_combinedropship = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Aircraft = true ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_combinegunship = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Aircraft = true ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_helicopter = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Aircraft = true ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_advisor = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_rollermine = {relClass = "CLASS_COMBINE", func = function(ent)
		ent.CanBeEngaged = function(_, otherEnt, distance)
			return distance <= 256
		end
		if ent:HasSpawnFlags(262144) then -- Hacked rollermine (SF_ROLLERMINE_HACKED)
			return "CLASS_PLAYER_ALLY"
		elseif ent:HasSpawnFlags(SF_ROLLERMINE_FRIENDLY) then -- Harmless rollermine
			ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE
		end
	end},
	npc_turret_ground = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Turret = true end},
	npc_turret_floor = {relClass = "CLASS_COMBINE", func = function(ent)
		ent.VJ_ID_Turret = true
		if ent:HasSpawnFlags(SF_FLOOR_TURRET_CITIZEN) then -- Resistance turret
			return "CLASS_PLAYER_ALLY"
		end
	end},
	npc_turret_ceiling = {relClass = "CLASS_COMBINE", func = function(ent) ent.VJ_ID_Turret = true end},
	npc_combine_camera = {relClass = "CLASS_COMBINE"},
	npc_enemyfinder_combinecannon = {relClass = "CLASS_COMBINE"},
	
	-- Zombies
	npc_zombie_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_zombie = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_fastzombie = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_fastzombie_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_poisonzombie = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_zombine = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	npc_headcrab_fast = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	npc_headcrab_black = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	npc_headcrab_poison = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	npc_headcrab = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	monster_zombie = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end},
	monster_bigmomma = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Boss = true end},
	monster_headcrab = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	monster_babycrab = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Headcrab = true end},
	npc_zombie_security = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_scientist = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_hev = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_grunt = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_scientist_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_security_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_hev_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	npc_zombie_grunt_torso = {relClass = "CLASS_ZOMBIE", func = function(ent) ent.VJ_ID_Undead = true end}, -- BM
	
	-- Antlions
	npc_antlion = {relClass = "CLASS_ANTLION"},
	npc_antlionguard = {relClass = "CLASS_ANTLION", func = function(ent) ent.VJ_ID_Boss = true end},
	npc_antlion_worker = {relClass = "CLASS_ANTLION"},
	npc_antlion_grub = {relClass = "CLASS_ANTLION"},

	-- Xen
	npc_ichthyosaur = {relClass = "CLASS_XEN"},
	monster_bullchicken = {relClass = "CLASS_XEN"},
	monster_alien_grunt = {relClass = "CLASS_XEN"},
	monster_alien_slave = {relClass = "CLASS_XEN"},
	monster_alien_controller = {relClass = "CLASS_XEN", func = function(ent) ent.MovementType = VJ_MOVETYPE_AERIAL end},
	monster_houndeye = {relClass = "CLASS_XEN"},
	monster_gargantua = {relClass = "CLASS_XEN", func = function(ent) ent.VJ_ID_Boss = true end},
	monster_nihilanth = {relClass = "CLASS_XEN", func = function(ent) ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	monster_tentacle = {relClass = "CLASS_XEN"},
	monster_ichthyosaur = {relClass = "CLASS_XEN", func = function(ent) ent.MovementType = VJ_MOVETYPE_AQUATIC end},
	monster_leech = {relClass = "CLASS_XEN", func = function(ent) ent.MovementType = VJ_MOVETYPE_AQUATIC end},
	
	-- HECU
	monster_human_grunt = {relClass = "CLASS_UNITED_STATES"},
	monster_sentry = {relClass = "CLASS_UNITED_STATES", func = function(ent) ent.VJ_ID_Turret = true end},
	monster_apache = {relClass = "CLASS_UNITED_STATES", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Aircraft = true ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	monster_osprey = {relClass = "CLASS_UNITED_STATES", func = function(ent) ent.VJ_ID_Vehicle = true ent.VJ_ID_Aircraft = true ent.VJ_ID_Boss = true ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_human_grunt = {relClass = "CLASS_UNITED_STATES"}, -- BM
	npc_human_commander = {relClass = "CLASS_UNITED_STATES"}, -- BM
	npc_human_medic = {relClass = "CLASS_UNITED_STATES"}, -- BM
	npc_human_grenadier = {relClass = "CLASS_UNITED_STATES"}, -- BM
	
	-- Black Ops
	monster_human_assassin = {relClass = "CLASS_BLACKOPS"},
	
	-- Portal
	npc_portal_turret_floor = {relClass = "CLASS_APERTURE", func = function(ent) ent.VJ_ID_Turret = true end},
	npc_rocket_turret = {relClass = "CLASS_APERTURE"},
	npc_security_camera = {relClass = "CLASS_APERTURE"},
	npc_wheatley_boss = {relClass = "CLASS_APERTURE", func = function(ent) ent.VJ_ID_Boss = true end},
	
	-- Hostile to all
	npc_barnacle = {func = function(ent)
		ent.CanBeEngaged = function(_, otherEnt, distance)
			if otherEnt.IsVJBaseSNPC_Human then
				return distance <= 800
			else
				return (otherEnt.HasRangeAttack and distance <= 800) or (distance <= (otherEnt.MeleeAttackDamageDistance or 120))
			end
		end
	end},
	monster_barnacle = {func = function(ent)
		ent.CanBeEngaged = function(_, otherEnt, distance)
			if otherEnt.IsVJBaseSNPC_Human then
				return distance <= 800
			else
				return (otherEnt.HasRangeAttack and distance <= 800) or (distance <= (otherEnt.MeleeAttackDamageDistance or 120))
			end
		end
	end},
	
	-- Nature (Passive animals)
	npc_crow = {func = function(ent) ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_pigeon = {func = function(ent) ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE ent.MovementType = VJ_MOVETYPE_AERIAL end},
	npc_seagull = {func = function(ent) ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE ent.MovementType = VJ_MOVETYPE_AERIAL end},
	monster_cockroach = {func = function(ent) ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE end},
	monster_flyer = {func = function(ent) ent.Behavior = VJ_BEHAVIOR_PASSIVE_NATURE ent.MovementType = VJ_MOVETYPE_AERIAL end},
}
local ignoredNPCs = {npc_cranedriver = true, npc_missiledefense = true, monster_generic = true, monster_furniture = true, npc_furniture = true, npc_helicoptersensor = true, monster_gman = true, npc_grenade_frag = true, bullseye_strider_focus = true, npc_bullseye = true, npc_enemyfinder = true, hornet = true}
local dangerEnts = {m9k_thrown_nitrox = true, m9k_nitro_vapor = true, m9k_nervegasnade = true, m9k_released_poison = true, m9k_mad_c4 = true}
local grenadeEnts = {npc_grenade_frag = true, grenade_hand = true, obj_spore = true, obj_grenade = true, obj_handgrenade = true, doom3_grenade = true, fas2_thrown_m67 = true, cw_grenade_thrown = true, obj_cpt_grenade = true, cw_flash_thrown = true, ent_hl1_grenade = true, rtbr_grenade_frag = true, ent_ins_m67 = true, ent_ins_rgd5 = true, csgo_hegrenade_projectile = true, csgo_incgrenade_projectile = true, bb_throwncssfrag = true, ent_doimills = true, ent_doimk2 = true, ent_doino69 = true, ent_doistielhandgranate = true, m9k_thrown_m61 = true, m9k_thrown_sticky_grenade = true, sent_uh_grenade = true, stalker_grenade_f1_ent = true, stalker_grenade_rgd_ent = true}
local grenadeGrabbableEnts = {npc_grenade_frag = true, obj_spore = true, obj_handgrenade = true, obj_cpt_grenade = true, cw_grenade_thrown = true, cw_flash_thrown = true, cw_smoke_thrown = true, ent_hl1_grenade = true, rtbr_grenade_frag = true, ent_ins_m67 = true, ent_ins_rgd5 = true, csgo_hegrenade_projectile = true, bb_throwncssfrag = true, ent_doimills = true, ent_doimk2 = true, ent_doino69 = true, ent_doistielhandgranate = true, m9k_thrown_m61 = true, sent_uh_grenade = true, stalker_grenade_f1_ent = true, stalker_grenade_rgd_ent = true}
local attackableEnts = {prop_physics = true, prop_physics_multiplayer = true, prop_physics_respawnable = true, prop_physics_override = true, prop_sphere = true, func_breakable = true, func_physbox = true, prop_door_rotating = true, item_item_crate = true, prop_glados_core = true, weapon_striderbuster = true}
local destructibleEnts = {func_breakable_surf = true, sent_sakariashelicopter = true}
local propEnts = {prop_physics = true, prop_physics_multiplayer = true, prop_physics_respawnable = true, prop_physics_override = true, prop_sphere = true}
--
hook.Add("OnEntityCreated", "VJ_OnEntityCreated", function(ent)
	local entClass = fGetClass(ent)
	local entData = fGetTable(ent)
	
	if ent:IsNPC() or ent:IsNextBot() then
		entData.VJ_ID_Living = true
		if SERVER and !ignoredNPCs[entClass] then
			local entInfo = entInfos[entClass]
			local entIsVJ = entData.IsVJBaseSNPC
			if entIsVJ then
				entData.NextProcessT = CurTime() + math.Rand(0.15, 1)
			elseif entInfo then
				entData.AlliedWithPlayerAllies = true
			end
			-- Wait 0.1 seconds to make sure the NPC is initialized properly (key values, spawn flags, etc.)
			timer.Simple(0.1, function()
				if !IsValid(ent) then return end
				if entIsVJ then
					if !entData.RelationshipEnts then entData.RelationshipEnts = {} end
					if !entData.RelationshipMemory then entData.RelationshipMemory = {} end
				-- Apply the appropriate class for non-VJ NPCs
				else
					local entInfoClass = entInfo and entInfo.relClass
					if entInfo and entInfo.func then
						entInfoClass = entInfo.func(ent) or entInfoClass
					end
					if entInfoClass and !entData.VJ_NPC_Class then
						entData.VJ_NPC_Class = {entInfoClass}
						if entInfoClass == "CLASS_PLAYER_ALLY" then
							entData.AlliedWithPlayerAllies = true
						end
					end
				end

				local cvSeePlys = !VJ_CVAR_IGNOREPLAYERS
				local entEneCount = 1
				local entIsNature = entData.Behavior == VJ_BEHAVIOR_PASSIVE_NATURE
				for _, other in ents.Iterator() do
					if other == ent or !other.VJ_ID_Living then continue end
					local otherClass = fGetClass(other)
					if ignoredNPCs[otherClass] then continue end
					local otherData = fGetTable(other)
					-- Add enemies to the created entity if it's a VJ Base NPC
					if entIsVJ then
						entData.ValidateNoCollide(ent, other)
						if (other:IsNPC() and entClass != otherClass and otherData.Behavior != VJ_BEHAVIOR_PASSIVE_NATURE) or (other:IsPlayer() and cvSeePlys) or other:IsNextBot() then
							entData.RelationshipEnts[entEneCount] = other
							if !entData.RelationshipMemory[other] then entData.RelationshipMemory[other] = {} end
							entEneCount = entEneCount + 1
						end
					end
					-- Add the created entity to the list of possible enemies of existing VJ Base NPCs
					if !entIsNature and entClass != otherClass and otherData.IsVJBaseSNPC then
						local noMem = !otherData.RelationshipMemory[ent]
						if noMem or !VJ.HasValue(otherData.RelationshipEnts, ent) then -- Prevent duplicate entries
							otherData.RelationshipEnts[#otherData.RelationshipEnts + 1] = ent
						end
						if noMem then otherData.RelationshipMemory[ent] = {} end
					end
				end
			end)
		end
	elseif ent:IsPlayer() then
		entData.VJ_ID_Living = true
		entData.VJ_ID_Healable = true
		entData.VJ_SD_InvestTime = 0
		entData.VJ_SD_InvestLevel = 0
		if SERVER then
			if !entData.VJ_NPC_Class then
				entData.VJ_NPC_Class = {"CLASS_PLAYER_ALLY"}
			end
			if !VJ_CVAR_IGNOREPLAYERS then
				for _, npc in ents.Iterator() do
					if npc:IsNPC() and npc.IsVJBaseSNPC then
						npc.RelationshipEnts[#npc.RelationshipEnts + 1] = ent
						npc.RelationshipMemory[ent] = {}
					end
				end
			end
			if !VJ_RecipientFilter then
				VJ_RecipientFilter = RecipientFilter()
			end
			VJ_RecipientFilter:AddAllPlayers()
		end
	else
		-- Run for server AND client to make sure the tags are shared!
		if dangerEnts[entClass] then
			entData.VJ_ID_Danger = true
		end
		if grenadeEnts[entClass] then
			entData.VJ_ID_Grenade = true
			if grenadeGrabbableEnts[entClass] then
				entData.VJ_ID_Grabbable = true
			end
		end
		if attackableEnts[entClass] then
			entData.VJ_ID_Attackable = true
			if propEnts[entClass] then
				entData.VJ_ID_Prop = true
			end
		end
		if destructibleEnts[entClass] or entData.IsScar then
			entData.VJ_ID_Destructible = true
		end
	end
end)

hook.Add("Initialize", "VJ_Initialize", function()
	RunConsoleCommand("sv_pvsskipanimation", "0") -- Fix attachments, bones, positions, angles etc. being broken in NPCs!
end)

hook.Add("EntityEmitSound", "VJ_EntityEmitSound", function(data)
	//print("---------------------------")
	//PrintTable(data)
	local ent = data.Entity
	if !IsValid(ent) then return end
	if SERVER then
		local entData = fGetTable(ent)
		if data.SoundLevel < 75 or !entData.VJ_ID_Living or entData.Dead then return end
		if ent:IsPlayer() and string_sub(data.OriginalSoundName, 1, 16) == "player/footsteps" and (ent:Crouching() or (ent:KeyDown(IN_WALK) and !ent:IsSprinting())) then -- Quiet player movement
			return
		end
		entData.VJ_SD_InvestTime = CurTime()
		entData.VJ_SD_InvestLevel = (data.SoundLevel * data.Volume) + (data.Volume <= 0.4 and 15 or 0)
	-- Disable model footstep sounds for VJ NPCs unless specified otherwise
	elseif ent:IsNPC() and ent.IsVJBaseSNPC and (string_sub(data.OriginalSoundName, -8) == "stepleft" or string_sub(data.OriginalSoundName, -9) == "stepright") then
		return ent:MatFootStepQCEvent(data)
	end
end)

if SERVER then
	hook.Add("EntityFireBullets", "VJ_EntityFireBullets", function(ent, data)
		if IsValid(ent) and ent.IsVJBaseSNPC then
			local funcCustom = ent.OnFireBullet; if funcCustom then funcCustom(ent, data) end
		end
	end)
	
	local function VJ_NPCPLY_DEATH(ent, attacker, inflictor)
		if ent != attacker and IsValid(attacker) and attacker.IsVJBaseSNPC then
			local wasLast = !IsValid(attacker:GetEnemy()) or (attacker.EnemyData.VisibleCount <= 1)
			attacker:OnKilledEnemy(ent, inflictor, wasLast)
			-- If its the last enemy then --> (If there no valid enemy) OR (The number of enemies is 1 or less)
			if !attacker.KilledEnemySoundLast or wasLast then
				attacker:PlaySoundSystem("KilledEnemy")
			end
			attacker:MaintainRelationships()
		end
	end
	hook.Add("OnNPCKilled", "VJ_OnNPCKilled", VJ_NPCPLY_DEATH)
	hook.Add("PlayerDeath", "VJ_PlayerDeath", function(victim, inflictor, attacker)
		VJ_NPCPLY_DEATH(victim, attacker, inflictor) -- Arguments are flipped between the hooks for some reason...
		
		-- Let allied VJ NPCs know that the player died
		for _, ent in ipairs(ents.FindInSphere(victim:GetPos(), 800)) do
			if ent.IsVJBaseSNPC and ent:Disposition(victim) == D_LI then
				ent:OnAllyKilled(victim)
				ent:PlaySoundSystem("AllyDeath")
			end
		end
	end)
	
	hook.Add("PlayerCanPickupWeapon", "VJ_PlayerCanPickupWeapon", function(ply, wep)
		if wep.IsVJBaseWeapon then
			if (CurTime() - wep:GetCreationTime()) < 0.15 then
				return true
			elseif wep.OwnerIsNPC and vj_npc_wep_ply_pickup:GetInt() == 0 then
				return false
			elseif ply:GetInfoNum("vj_wep_autopickup", 0) == 1 then
				return true
			end
			return ply:KeyPressed(IN_USE) and ply:GetEyeTrace().Entity == wep
		end
	end)
	
	hook.Add("PlayerSelectSpawn", "VJ_PlayerSelectSpawn", function(ply)
		local points = {}
		for _, sPoint in ipairs(ents.FindByClass("sent_vj_ply_spawn")) do
			if sPoint.Active then
				points[#points + 1] = sPoint
			end
		end
		return VJ.PICK(points) or nil
	end)
end

--------------------------------------=[ Convar Callbacks ]=--------------------------------------
cvars.AddChangeCallback("ai_ignoreplayers", function(name, oldValue, newValue)
	if tonumber(newValue) == 0 then -- Turn off ignore players
		VJ_CVAR_IGNOREPLAYERS = false
		if SERVER then
			for _, ent in ents.Iterator() do
				if ent:IsNPC() and ent.IsVJBaseSNPC then
					for _, ply in player.Iterator() do
						ent.RelationshipEnts[#ent.RelationshipEnts + 1] = ply
						if !ent.RelationshipMemory[ply] then
							ent.RelationshipMemory[ply] = {}
						end
					end
				end
			end
		end
	else -- Turn on ignore players
		VJ_CVAR_IGNOREPLAYERS = true
		if SERVER then
			for _, ent in ents.Iterator() do
				if ent.IsVJBaseSNPC then
					if ent.IsFollowing and ent.FollowData.Target:IsPlayer() then ent:ResetFollowBehavior() end -- Reset the NPC's follow system if it's following a player
					local relationEnts = ent.RelationshipEnts
					//local relationData = ent.RelationshipMemory -- Keep the relationship data
					local it = 1
					while it <= #relationEnts do
						local relationEnt = relationEnts[it]
						if IsValid(relationEnt) and relationEnt:IsPlayer() then
							ent:AddEntityRelationship(relationEnt, D_NU, 10) -- Make the player neutral
							-- Reset the NPC's enemy if it's a player
							local ene = ent:GetEnemy()
							if IsValid(ene) and ene == relationEnt then
								ent:ResetEnemy()
							end
							table_remove(relationEnts, it) -- Remove the player from possible enemy table
							//relationData[relationEnt] = nil
						else
							it = it + 1
						end
					end
				end
			end
		end
	end
end)

cvars.AddChangeCallback("ai_disabled", function(name, oldValue, newValue)
	VJ_CVAR_AI_ENABLED = tonumber(newValue) != 1
end)