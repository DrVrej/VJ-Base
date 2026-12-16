AddCSLuaFile("shared.lua")
include("shared.lua")
include("vj_base/ai/base_tank.lua")
/*-----------------------------------------------
	*** Copyright (c) 2012-2026 by DrVrej, All rights reserved. ***
	No parts of this code or any of its contents may be reproduced, copied, modified or adapted,
	without the prior written consent of the author, unless otherwise indicated for stand-alone materials.
-----------------------------------------------*/
ENT.StartHealth = 0
ENT.MovementType = VJ_MOVETYPE_STATIONARY
ENT.CanTurnWhileStationary = false
ENT.GodMode = true
ENT.EnemyDetection = false
ENT.CallForHelp = false

--------------------------------------=[ CORE ]=--------------------------------------
ENT.Tank_PitchLimit = 8.5 -- Maximum vertical (up/down) angle difference for the enemy to be considered reachable
ENT.Tank_YawLimit = 5 -- Maximum horizontal (left/right) angle difference from the enemy before the tank can fire
ENT.Tank_AngleOffset = 0 -- Use to offset the forward angle if the model's y-axis isn't facing the correct direction
ENT.Tank_TurningSpeed = 5 -- How fast the gun moves as it's aiming towards an enemy

--------------------------------------=[ PROJECTILE ]=--------------------------------------
ENT.Tank_HasShellAttack = true
ENT.Tank_Shell_FireMin = 350 -- If the enemy is closer than this number, than don't shoot!
ENT.Tank_Shell_FireMax = false -- If the enemy is higher than this number, than don't shoot! | false = No limit as long as enemy is within max sight distance
ENT.Tank_Shell_NextFireTime = 0 -- Delay between each fire, triggered the moment when the shell leaves the tank | It can NOT even reload if this delay is active!
ENT.Tank_Shell_TimeUntilFire = 2.5 -- Delay until it fires the shell (Ran after reloading) | If Failure: it will instantly fire it the moment it's facing the enemy again!
ENT.Tank_Shell_SpawnPos = Vector(-170, 0, 65)
ENT.Tank_Shell_Entity = "obj_vj_rocket" -- Shell entity to spawn
ENT.Tank_Shell_VelocitySpeed = 4000 -- How fast should the shell travel?
ENT.Tank_Shell_MuzzleFlashPos = Vector(0, -235, 18)
ENT.Tank_Shell_ParticlePos = Vector(-205, 0, 72)

--------------------------------------=[ SOUND ]=--------------------------------------
	---------= Gun turning | Recommended to use looping WAV sounds! =---------
ENT.HasMoveSound = true
ENT.Tank_SoundTbl_Turning = "vj_base/vehicles/armored/gun_move2.wav"
ENT.Tank_TurningSoundLevel = 80
ENT.Tank_TurningSoundPitch = VJ.SET(100, 100)

	---------= Reload =---------
ENT.HasReloadShellSound = true
ENT.Tank_SoundTbl_ReloadShell = "vj_base/vehicles/armored/gun_reload.wav"
ENT.Tank_ReloadShellSoundLevel = 75
ENT.Tank_ReloadShellSoundPitch = VJ.SET(90, 100)

	---------= Fire =---------
ENT.HasFireShellSound = true
ENT.Tank_SoundTbl_FireShell = "VJ.NPC_Tank.Fire"
ENT.Tank_FireShellSoundLevel = 140
ENT.Tank_FireShellSoundPitch = VJ.SET(90, 100)

--------------------------------------=[ HOOKS ]=--------------------------------------
-- Use the functions below to customize or add new systems and behaviors
-- Use "self.BaseClass.FuncName(self)" or "baseclass.Get(baseName).FuncName(self)" to run the base code as well when overriding functions not listed below

function ENT:Tank_Init() end

function ENT:Tank_OnThink() end -- Return true to disable the default base code (Its just the Tank_UpdateIdleParticles)

-- UNCOMMENT TO USE
-- function ENT:Tank_OnThinkActive() end

function ENT:Tank_OnPrepareShell() end

--[[
Called when the tank is firing its shell

=-=-=| PARAMETERS |=-=-=
	1. status [string] : Type of update that is occurring, holds one of the following states:
		-> "Init" : Before the shell is created, can be used to override the shell entity code
				USAGE EXAMPLES -> Create completely custom shell entity code
				PARAMETERS
					5. statusData [nil]
				RETURNS
					-> [nil | bool] : Returning true will NOT let the base shell execute, effectively overriding it entirely (Effects still run!)
		-> "OnCreate" : Right after the shell is created but before anything is set
				USAGE EXAMPLES -> Set an spawn value for the projectile, such various types of shells inside a single projectile class
				PARAMETERS
					5. statusData [entity] : The newly created shell entity (but not spawned!)
				RETURNS
					-> [nil | vector] : Returning a vector to override the spawn position
		-> "OnSpawn" : After the shell has spawned
				USAGE EXAMPLES -> Override the default velocity
				PARAMETERS
					5. statusData [entity] : The newly spawned shell entity
				RETURNS
					-> [nil | bool] : Returning true will NOT let the base velocity apply
		-> "Effects" : Firing effects including dynamic light, particles, muzzle flash, world shake, etc.
				USAGE EXAMPLES -> Add extra effects | Override the base effects completely
				PARAMETERS
					5. statusData [nil]
				RETURNS
					-> [nil | bool] : Returning true will NOT let the base effects be created
	2. statusData [nil | entity] : Depends on `status` value, refer to it for more details

=-=-=| RETURNS |=-=-=
	-> [nil | bool | vector] : Depends on `status` value, refer to it for more details
--]]
function ENT:Tank_OnFireShell(status, statusData) end

-- UNCOMMENT TO USE
-- function ENT:Tank_UpdateIdleParticles()
-- 	-- Example:
-- 	local spawnPos = self:GetPos() + self:GetForward() * -100 + self:GetUp() * 40
-- 	local effectData = EffectData()
-- 	effectData:SetScale(1)
-- 	effectData:SetEntity(self)
-- 	effectData:SetOrigin(spawnPos + self:GetRight() * 20)
-- 	util.Effect("VJ_VehicleExhaust", effectData, true, true)
-- 	effectData:SetOrigin(spawnPos + self:GetRight() * -20)
-- 	util.Effect("VJ_VehicleExhaust", effectData, true, true)
-- end

------------------------------------------------------------------------------------------------------------------------------------------------
--------------------------------------=[ ///// BASE IMPLEMENTATION BELOW | Override with caution! \\\\\ ]=--------------------------------------
------------------------------------------------------------------------------------------------------------------------------------------------
ENT.Tank_FacingTarget = false -- Is it facing the enemy?
ENT.Tank_Status = 0 -- 0 = Can fire | 1 = Can NOT fire
ENT.Tank_Shell_NextFireT = 0
ENT.Tank_NextIdleParticles = 0

local TANK_SHELL_STATUS_EMPTY = 0
local TANK_SHELL_STATUS_RELOADING = 1
local TANK_SHELL_STATUS_READY = 2
ENT.Tank_Shell_Status = TANK_SHELL_STATUS_EMPTY

local vj_npc_range = GetConVar("vj_npc_range")
local vj_npc_reduce_vfx = GetConVar("vj_npc_reduce_vfx")

local metaEntity = FindMetaTable("Entity")
local fGetTable = metaEntity.GetTable

function ENT:Init()
	self:SetSolid(SOLID_NONE)
	self.Tank_NextIdleParticles = CurTime() + 1
	self.DeathAnimationCodeRan = true -- So corpse doesn't fly away on death (Take this out if not using death explosion sequence)
	self:SetPhysicsDamageScale(0) -- Take no physics damage
	if vj_npc_range:GetInt() == 0 then self.Tank_HasShellAttack = false end
	self:Tank_Init()
	-- !!!!!!!!!!!!!! DO NOT USE !!!!!!!!!!!!!! [Backwards Compatibility!]
	if self.CustomInitialize_CustomTank then self:CustomInitialize_CustomTank() end
	if self.Tank_AngleDiffuseFiringLimit then self.Tank_YawLimit = self.Tank_AngleDiffuseFiringLimit end
	--
end

function ENT:OnThink()
	local my = fGetTable(self)
	if my.Tank_OnThink(self) != true and vj_npc_reduce_vfx:GetInt() == 0 and my.Tank_NextIdleParticles < CurTime() then
		local fUpdateIdleParticle = my.Tank_UpdateIdleParticles; if fUpdateIdleParticle then fUpdateIdleParticle(self) end
		my.Tank_NextIdleParticles = CurTime() + 0.1
	end
end

function ENT:OnThinkActive()
	local my = fGetTable(self)
	if my.Dead then return end
	local parent = self:GetParent()
	if !IsValid(parent) then return end
	if my.VJ_NPC_Class != parent.VJ_NPC_Class then
		my.VJ_NPC_Class = parent.VJ_NPC_Class
		my.AlliedWithPlayerAllies = parent.AlliedWithPlayerAllies
	end
	local ene = parent:GetEnemy()
	self:SetEnemy(ene)
	local fOnThinkActive = my.Tank_OnThinkActive; if fOnThinkActive then fOnThinkActive(self) end
	self:SelectSchedule()
	my.Tank_FacingTarget = false
	if my.Tank_Status == 0 then
		if IsValid(ene) then
			local myPos = self:GetPos()
			local enePos = ene:GetPos()
			local angEne = (enePos - myPos):Angle()
			local angYaw = (angEne.y - (self:GetAngles().y + my.Tank_AngleOffset) + 180) % 360 - 180 -- left(+) / right(-)
			local angPitch = (angEne.p + 180) % 360 - 180 -- up(-) / down(+)
			-- If the enemy is within the barrel firing limit AND its height is is reachable AND the enemy is not extremely close, then FIRE!
			if math.abs(angYaw) < my.Tank_YawLimit and math.abs(angPitch) < my.Tank_PitchLimit and my.EnemyData.Distance > my.Tank_Shell_FireMin then
				my.Tank_FacingTarget = true
				if my.Tank_HasShellAttack and self:Visible(ene) then
					my.Tank_PrepareShell(self)
				end
			-- Turn towards the enemy
			elseif math.abs(angYaw) > my.Tank_YawLimit then
				local ang = self:GetLocalAngles()
				ang.y = ang.y + math.Clamp(angYaw, -my.Tank_TurningSpeed, my.Tank_TurningSpeed)
				self:SetLocalAngles(ang)
				my.Tank_FacingTarget = false
				my.Tank_PlaySoundSystem(self, "Movement")
				return
			end
		else
			my.Tank_Status = 1
		end
	end
	
	VJ.STOPSOUND(my.CurrentTankMovingSound)
end

function ENT:SelectSchedule()
	local my = fGetTable(self)
	if my.Dead then return end
	
	local eneValid = IsValid(self:GetEnemy())
	my.PlayIdleSound(self, eneValid)
	my.MaintainIdleBehavior(self)
	
	if eneValid then
		-- Can always fire when being controlled
		if my.VJ_Controlled then
			my.Tank_Status = 0
		else
			-- Between these 2 limits it can fire!
			local eneDist = my.EnemyData.Distance
			if eneDist < (my.Tank_Shell_FireMax or self:GetMaxLookDistance()) and eneDist > my.Tank_Shell_FireMin then
				my.Tank_Status = 0
			-- Out of range, can't fire!
			else
				my.Tank_Status = 1
			end
		end
	end
end

function ENT:Tank_PrepareShell()
	local my = fGetTable(self)
	if (CurTime() < my.Tank_Shell_NextFireT) or (self:GetParent().VJ_Controlled and !self:GetParent().VJ_Controller:GetPlayer():KeyDown(IN_ATTACK2)) then return end
	
	-- If it's already ready, then just fire it!
	if my.Tank_Shell_Status == TANK_SHELL_STATUS_READY then
		my.Tank_FireShell(self)
	-- Otherwise reload and fire
	elseif my.Tank_Shell_Status == TANK_SHELL_STATUS_EMPTY then
		my.Tank_OnPrepareShell(self)
		my.Tank_PlaySoundSystem(self, "ShellReload")
		my.Tank_Shell_Status = TANK_SHELL_STATUS_RELOADING
		local ene = self:GetEnemy()
		if IsValid(ene) and (!ene:IsNPC() or ene:GetEnemy() == self:GetParent()) then -- Don't run away when you don't even know that the tank exists!
			sound.EmitHint(SOUND_DANGER, ene:GetPos() + ene:OBBCenter(), 80, my.Tank_Shell_TimeUntilFire, self)
		end
		timer.Create("timer_shell_attack" .. self:EntIndex(), my.Tank_Shell_TimeUntilFire, 1, function()
			local my2 = fGetTable(self)
			my2.Tank_Shell_Status = TANK_SHELL_STATUS_READY
			my2.Tank_FireShell(self)
		end)
	end
end

function ENT:Tank_FireShell()
	local my = fGetTable(self)
	local ene = self:GetEnemy()
	if !VJ_CVAR_AI_ENABLED or my.Dead or !my.Tank_FacingTarget or !IsValid(ene) then return end
	if self:Visible(ene) then
		my.Tank_PlaySoundSystem(self, "ShellFire")
		
		if my.Tank_OnFireShell(self, "Init") != true then
			local shell = ents.Create(my.Tank_Shell_Entity)
			local spawnPos = my.Tank_OnFireShell(self, "OnCreate", shell)
			if !isvector(spawnPos) then
				spawnPos = self:LocalToWorld(my.Tank_Shell_SpawnPos)
			end
			local calculatedVel;
			if my.Tank_FacingTarget then
				calculatedVel = (ene:GetPos() + ene:OBBCenter() - spawnPos):GetNormalized() * my.Tank_Shell_VelocitySpeed
			else -- Not facing just shoot straight ahead
				calculatedVel = self:GetForward()
				calculatedVel:Rotate(Angle(0, my.Tank_AngleOffset, 0))
				calculatedVel = calculatedVel * my.Tank_Shell_VelocitySpeed
			end
			shell:SetPos(spawnPos)
			shell:SetAngles(calculatedVel:Angle())
			shell:Spawn()
			shell:Activate()
			shell:SetOwner(self)
			if my.Tank_OnFireShell(self, "OnSpawn", shell) != true then
				local phys = shell:GetPhysicsObject()
				if IsValid(phys) then
					phys:SetVelocity(calculatedVel)
				end
			end
		end
		if my.Tank_OnFireShell(self, "Effects") != true then
			local myAng = self:GetAngles()
			local myAngForward = myAng + Angle(0, my.Tank_AngleOffset, 0)
			local muzzleFlashPos = self:LocalToWorld(my.Tank_Shell_MuzzleFlashPos)
			util.ScreenShake(self:GetPos(), 100, 200, 1, 2500)
			
			-- Muzzle flash
			local muzzleFlash = ents.Create("env_muzzleflash")
			muzzleFlash:SetPos(muzzleFlashPos)
			muzzleFlash:SetAngles(myAngForward)
			muzzleFlash:SetKeyValue("scale", "10")
			muzzleFlash:Fire("Fire")
			muzzleFlash:Fire("Kill", nil, 0.2)
			
			-- Muzzle flash light
			local lightFire = ents.Create("light_dynamic")
			lightFire:SetKeyValue("brightness", "4")
			lightFire:SetKeyValue("distance", "400")
			lightFire:SetPos(muzzleFlashPos)
			lightFire:Fire("Color", "255 150 60")
			lightFire:Spawn()
			lightFire:Activate()
			lightFire:Fire("TurnOn")
			lightFire:Fire("Kill", nil, 0.1)
			
			-- Smoke effect
			local smokeWhite = ents.Create("info_particle_system")
			smokeWhite:SetKeyValue("effect_name", "vj_smoke_white_medium")
			smokeWhite:SetPos(self:LocalToWorld(my.Tank_Shell_ParticlePos))
			smokeWhite:SetAngles(myAngForward)
			smokeWhite:SetParent(self)
			smokeWhite:Spawn()
			smokeWhite:Activate()
			smokeWhite:Fire("Start")
			smokeWhite:Fire("Kill", nil, 6)
			
			-- Dust effect
			local dust = EffectData()
			dust:SetOrigin(self:GetParent():GetPos())
			dust:SetScale(800)
			util.Effect("ThumperDust", dust)
			
			//local smoke = ents.Create("env_smoketrail")
			//smoke:SetPos(self:LocalToWorld(my.Tank_Shell_ParticlePos))
			//smoke:SetAngles(myAngForward)
			//smoke:SetKeyValue("opacity", "1")
			//smoke:SetKeyValue("spawnrate", "15")
			//smoke:SetKeyValue("lifetime", "5")
			//smoke:SetKeyValue("startsize", "1")
			//smoke:SetKeyValue("endsize", "50")
			//smoke:SetKeyValue("spawnradius", "5")
			//smoke:SetKeyValue("startcolor", "255 255 255 255")
			//smoke:SetKeyValue("endcolor", "255 255 255 255")
			//smoke:SetKeyValue("minspeed", "30")
			//smoke:SetKeyValue("maxspeed", "50")
			//smoke:SetKeyValue("mindirectedspeed", "50")
			//smoke:SetKeyValue("maxdirectedspeed", "75")
			//smoke:SetParent(self)
			//smoke:Spawn()
			//smoke:Activate()
			//smoke:Fire("Kill", nil, 4)
		end
		my.Tank_Shell_Status = TANK_SHELL_STATUS_EMPTY
		my.Tank_Shell_NextFireT = CurTime() + my.Tank_Shell_NextFireTime
	else -- Not visible
		my.Tank_FacingTarget = false
	end
end

function ENT:OnCreateDeathCorpse(dmginfo, hitgroup, corpse)
	local corpsePhys = corpse:GetPhysicsObject()
	if IsValid(corpsePhys) then
		corpsePhys:AddVelocity(Vector(math.Rand(-200, 200), math.Rand(-200, 200), math.Rand(200, 400)))
		corpsePhys:AddAngleVelocity(Vector(math.Rand(-100, 100), math.Rand(-100, 100), math.Rand(-100, 100)))
	end
end

function ENT:CustomOnRemove()
	VJ.STOPSOUND(self.CurrentTankMovingSound)
	timer.Remove("timer_shell_attack" .. self:EntIndex())
end

function ENT:Tank_PlaySoundSystem(sdSet)
	local my = fGetTable(self)
	if !my.HasSounds or !sdSet then return end
	if sdSet == "Movement" then
		if my.HasMoveSound then
			local curMoveSD = my.CurrentTankMovingSound
			if !curMoveSD or (curMoveSD and !curMoveSD:IsPlaying()) then
				VJ.STOPSOUND(curMoveSD)
				my.CurrentTankMovingSound = VJ.CreateSound(self, VJ.PICK(my.Tank_SoundTbl_Turning), my.Tank_TurningSoundLevel, math.random(my.Tank_TurningSoundPitch.a, my.Tank_TurningSoundPitch.b))
			end
		end
	elseif sdSet == "ShellFire" then
		if my.HasFireShellSound then
			VJ.EmitSound(self, VJ.PICK(my.Tank_SoundTbl_FireShell), my.Tank_FireShellSoundLevel, math.random(my.Tank_FireShellSoundPitch.a, my.Tank_FireShellSoundPitch.b))
		end
	elseif sdSet == "ShellReload" then
		if my.HasReloadShellSound then
			VJ.EmitSound(self, VJ.PICK(my.Tank_SoundTbl_ReloadShell), my.Tank_ReloadShellSoundLevel, math.random(my.Tank_ReloadShellSoundPitch.a, my.Tank_ReloadShellSoundPitch.b))
		end
	end
end