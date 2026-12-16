/*-----------------------------------------------
	*** Copyright (c) 2012-2026 by DrVrej, All rights reserved. ***
	No parts of this code or any of its contents may be reproduced, copied, modified or adapted,
	without the prior written consent of the author, unless otherwise indicated for stand-alone materials.
-----------------------------------------------*/
-- MOVETYPE_FLY | MOVETYPE_FLYGRAVITY
ENT.AA_NextMoveAnimTime = 0
ENT.AA_CurrentMoveAnim = false -- false = No animation set | -1 = Don't play an animation
ENT.AA_CurrentMoveAnimType = "Calm" -- "Calm" | "Alert"
ENT.AA_CurrentMoveMaxSpeed = 0
ENT.AA_CurrentMoveTime = 0 -- This is an approximation of how long it should take for the NPC to reach its destination
ENT.AA_CurrentMoveType = 0 -- 0 = Undefined | 1 = Wander | 2 = Regular Move-to | 3 = Chase Enemy Move-to
ENT.AA_CurrentMovePos = nil -- Current position it's moving to | This is the best variable to check if the NPC is currently moving or not
ENT.AA_CurrentMovePosDir = nil
ENT.AA_CurrentMoveDist = -1 -- Used to make sure we are making progress in case something blocks its path
ENT.AA_LastChasePos = nil
ENT.AA_DoingLastChasePos = false

local defPos = Vector()
local defAng = Angle()

local metaEntity = FindMetaTable("Entity")
local fGetTable = metaEntity.GetTable

--[[---------------------------------------------------------
	Stops the current NPC, similar to ground NPCs calling self:StopMoving()
-----------------------------------------------------------]]
function ENT:AA_StopMoving()
	local my = fGetTable(self)
	my.AA_CurrentMoveMaxSpeed = 0
	my.AA_CurrentMoveTime = 0
	my.AA_CurrentMoveType = 0
	my.AA_CurrentMovePos = nil
	my.AA_CurrentMovePosDir = nil
	my.AA_CurrentMoveDist = -1
	self:SetLocalVelocity(defPos)
end

--[[---------------------------------------------------------
	Moves to the provided destination (If it can)
		- dest = The destination to move to, it can be an entity or a vector
		- playAnim = Should it play movement animation? | DEFAULT: true
		- moveType = Type of movement animation it should do | DEFAULT: "Calm"
		- extra = Table that holds extra options to modify parts of the code
			- AddPos = Position that will be added to the given destination | DEFAULT: Vector()
			- FaceDest = Should it face the destination? | DEFAULT: true
			- FaceDestTarget = If the destination is an entity, it will face the entity instead of the move position | DEFAULT: false
			- IgnoreGround = If true, it will not do any ground checks | DEFAULT: false
			- ChaseEnemy = Used internally by ChaseEnemy, enables code that's used only for that | DEFAULT: false
-----------------------------------------------------------]]
local vecStart = Vector(0, 0, 30)
local vecEnd = Vector(0, 0, 40)
--
function ENT:AA_MoveTo(dest, playAnim, moveType, extra)
	local destVec = isvector(dest) and dest
	local my = fGetTable(self)
	if my.Dead or (!destVec and !IsValid(dest)) then return end
	moveType = moveType or "Calm" -- "Calm" | "Alert"
	extra = extra or {}
		local addPos = extra.AddPos or defPos -- This will be added to the given entity's position
	local moveSpeed = (moveType == "Calm" and my.Aerial_FlyingSpeed_Calm) or my.Aerial_FlyingSpeed_Alerted
	local debug = my.VJ_DEBUG
	local myPos = self:GetPos()
	local trFilter = {self, isentity(dest) and dest or NULL, "phys_bone_follower"} -- Pass in NULL when "dest" is not an entity otherwise filter will ignore everything after it!
	
	-- Initial checks for aquatic NPCs
	if my.MovementType == VJ_MOVETYPE_AQUATIC then
		moveSpeed = (moveType == "Calm" and my.Aquatic_SwimmingSpeed_Calm) or my.Aquatic_SwimmingSpeed_Alerted
		if debug then
			VJ.DEBUG_Print(self, "AA_MoveTo", "my WaterLevel: " .. self:WaterLevel() .. " | dest WaterLevel: " .. (destVec and "N/A" or dest:WaterLevel()))
		end
		-- NPC not fully in water, so forget the destination, instead wander OR go deeper into the war
		if self:WaterLevel() <= 2 then my.MaintainIdleBehavior(self, 1) return end
		-- If the destination is a vector then make sure it's in the water
		if destVec then
			local tr_aquatic = util.TraceLine({
				start = myPos,
				endpos = destVec,
				filter = trFilter,
				mask = MASK_WATER
			})
			if !tr_aquatic.Hit then my.MaintainIdleBehavior(self, 1) return end
			//print(tr_aquatic.Hit)
			//debugoverlay.Box(tr_aquatic.HitPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, VJ.COLOR_YELLOW)
		-- If the destination is not a vector, then make sure it's reachable
		else
			if dest:WaterLevel() <= 1 then
				-- Destination not in water, so forget the destination, instead wander OR go deeper into the war
				if dest:WaterLevel() == 0 then my.MaintainIdleBehavior(self, 1) return end
				local destCenter = dest:GetPos() + dest:OBBCenter()
				local trene = util.TraceLine({
					start = destCenter,
					endpos = destCenter + dest:GetUp() * -20,
					filter = trFilter
				})
				//PrintTable(trene)
				//debugoverlay.Box(trene.HitPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, VJ.COLOR_GREEN)
				if trene.Hit then return end
				//if IsValid(trene.Entity) and trene.Entity == dest then return end
			end
		end
	end
	
	-- Movement Calculations
	// local nearpos = self:GetNearestPositions(dest)
	local startPos = myPos + self:OBBCenter() + vecStart // nearpos.MyPosition
	local endPos = destVec or dest:GetPos() + dest:OBBCenter() + vecEnd // nearpos.EnemyPosition
	local tr = util.TraceHull({
		start = startPos,
		endpos = endPos,
		filter = trFilter,
		mins = self:OBBMins(),
		maxs = self:OBBMaxs()
	})
	local trHitPos = tr.HitPos
	//local groundLimited = false -- If true, it limited the ground because it was too close
	-- Preform ground check if:
		-- It's an aerial NPC AND it is not ignoring ground AND-
		-- It's NOT a chase enemy OR it is but the NPC doesn't have a melee attack
	if my.MovementType == VJ_MOVETYPE_AERIAL and extra.IgnoreGround != true and (!extra.ChaseEnemy or !my.HasMeleeAttack) then
		local tr_check1 = util.TraceLine({start = startPos, endpos = startPos + Vector(0, 0, -my.AA_GroundLimit), filter = trFilter})
		local tr_check2 = !tr_check1.Hit and util.TraceLine({start = trHitPos, endpos = trHitPos + Vector(0, 0, -my.AA_GroundLimit), filter = trFilter})
		if debug then
			VJ.DEBUG_Print(self, "AA_MoveTo", "checking ground...")
			debugoverlay.Box(startPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, Color(145, 255, 0))
			debugoverlay.Box(tr_check1.HitPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, Color(0, 183, 255))
		end
		-- If it hit the world, then we are too close to the ground, replace "tr" with a new position!
		if tr_check1.Hit or (tr_check2.Hit and !tr_check2.Entity:IsNPC()) then
			if debug then VJ.DEBUG_Print(self, "AA_MoveTo", "Ground Hit!", tr_check1.HitPos:Distance(startPos)) end
			//groundLimited = true
			endPos.z = (tr_check1.Hit and myPos.z or endPos.z) + my.AA_GroundLimit
			tr = util.TraceHull({
				start = startPos,
				endpos = endPos,
				filter = trFilter,
				mins = self:OBBMins(),
				maxs = self:OBBMaxs()
			})
			trHitPos = tr.HitPos
		end
	end
	
	if !destVec then
		-- If world is hit then our hitbox can't fully fit through the path to the destination
		if tr.HitWorld then
			if debug then VJ.DEBUG_Print(self, "AA_MoveTo", "hitworld") end
			-- If we are already going to the last destination...
			if my.AA_DoingLastChasePos then
				-- Its movement is finished, therefore it's not moving there anymore!
				if my.AA_CurrentMoveTime < CurTime() then
					my.AA_DoingLastChasePos = false
					my.AA_LastChasePos = nil
				-- It's moving there, don't interrupt!
				else
					return
				end
			-- If we have a last destination then move there!
			elseif my.AA_LastChasePos then
				if debug then debugoverlay.Box(my.AA_LastChasePos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, Color(0, 68, 255)) end
				my.AA_DoingLastChasePos = true
				tr = util.TraceHull({
					start = startPos,
					endpos = my.AA_LastChasePos,
					filter = trFilter,
					mins = self:OBBMins(),
					maxs = self:OBBMaxs()
				})
			end
		else
			my.AA_DoingLastChasePos = false
			my.AA_LastChasePos = trHitPos
		end
	end
	trHitPos = tr.HitPos
	if debug then
		util.ParticleTracerEx("Weapon_Combine_Ion_Cannon_Beam", tr.StartPos, trHitPos, false, self:EntIndex(), 0) //vortigaunt_beam
		debugoverlay.Box(trHitPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, Color(212, 0, 255))
	end
	
	local finalPos = trHitPos
	if tr.HitWorld and startPos:Distance(trHitPos) <= 16 then
		if debug then VJ.DEBUG_Print(self, "AA_MoveTo", "Forward Blocked!") end
		finalPos = endPos
		-- Make sure the trace actually went somewhere...
		if tr.Fraction > 0 then
			my.AA_LastChasePos = endPos
		end
	end
	if destVec then
		finalPos = finalPos + addPos
	else
		-- If the enemy is a bit above water, try to go for its GetPos, which is usually at its feet
		if my.MovementType == VJ_MOVETYPE_AQUATIC and dest:WaterLevel() < 3 then
			finalPos = dest:GetPos()
		end
		finalPos = finalPos + dest:GetForward() * addPos.x + dest:GetRight() * addPos.y + dest:GetUp() * addPos.z
	end
	if debug then ParticleEffect("vj_impact_dirty", finalPos, defAng, self) end
	
	-- Z Calculations
	-- BUG: Causes the NPC to go up / down VERY quickly!
	/*local velUp = 0
	local distZFinal = finalPos.z - startPos.z -- Distance between the hit position and the start position
	if !groundLimited then
		if distZFinal > 5 then -- Up
			if debug then VJ.DEBUG_Print(self, "AA_MoveTo", "GOING UP") end
			velUp = math.Clamp(distZFinal, 20, moveSpeed)
		elseif distZFinal < 5 then -- Down
			if debug then VJ.DEBUG_Print(self, "AA_MoveTo", "GOING DOWN") end
			velUp = -math.Clamp(math.abs(distZFinal), 20, moveSpeed)
		end
	end*/
	
	local currentSpeed = self:GetVelocity():Length()
	my.AA_CurrentMoveMaxSpeed = moveSpeed
	if my.AA_MoveAccelerate > 0 then moveSpeed = Lerp(FrameTime() * my.AA_MoveAccelerate, currentSpeed, moveSpeed) end
	
	-- Set the velocity
	local velPos = finalPos - startPos //+ self:GetUp() * velUp + self:GetForward()
		velPos:Normalize()
		velPos:Mul(moveSpeed)
	local velTime = math.sqrt((finalPos.x - startPos.x)^2 + (finalPos.y - startPos.y)^2) / math.max((currentSpeed + my.AA_CurrentMoveMaxSpeed) * 0.5, 1) -- Use 2D distance for timing
	if my.AA_MoveDecelerate > 1 then
		velTime = velTime + (1 / my.AA_MoveDecelerate)
	end
	local velTimeCur = CurTime() + velTime
	if velTimeCur == velTimeCur then -- Check for NaN
		my.AA_CurrentMoveTime = velTimeCur
		//my.NextIdleTime = velTimeCur
	end
	if extra.FaceDest != false and my.CanTurnWhileMoving then
		if extra.FaceDestTarget then
			my.SetTurnTarget(self, extra.ChaseEnemy and "Enemy" or dest, velTime)
		else
			-- Offset the arrival position so it does NOT turn 180 degrees back from where it traveled from
			local offsetFacing = finalPos + (finalPos - self:GetPos()):GetNormalized() * (my.AA_CurrentMoveMaxSpeed / 50)
			offsetFacing.z = finalPos.z
			my.SetTurnTarget(self, offsetFacing, velTime)
		end
		//my.AA_CurrentTurnAng = extra.ChaseEnemy and false or self:GetTurnAngle(self:GetTurnAngle((velPos):Angle()))
	end
	my.AA_CurrentMoveType = extra.ChaseEnemy and 3 or 2
	my.AA_CurrentMovePos = finalPos
	my.AA_CurrentMovePosDir = finalPos - startPos
	my.AA_CurrentMoveDist = -1
	self:SetLocalVelocity(velPos)
	
	-- Animations
	if playAnim != false then
		if my.AA_CurrentMoveAnimType != moveType then
			my.AA_CurrentMoveAnim = false
			my.AA_CurrentMoveAnimType = moveType
		end
	else
		my.AA_CurrentMoveAnim = -1
	end
end

--[[---------------------------------------------------------
	Makes the NPC wander, if it's aquatic then it will move deeper into water if it finds it necessary
		- playAnim = Should it play movement animation? | DEFAULT: true
		- moveType = Type of movement animation it should do | DEFAULT: "Calm"
		- extra = Table that holds extra options to modify parts of the code
			- FaceDest = Should it face the destination? | DEFAULT: true
			- IgnoreGround = If true, it will not do any ground checks | DEFAULT: false
-----------------------------------------------------------]]
function ENT:AA_IdleWander(playAnim, moveType, extra)
	local my = fGetTable(self)
	moveType = moveType or "Calm" -- "Calm" | "Alert"
	local moveSpeed = (moveType == "Calm" and my.Aerial_FlyingSpeed_Calm) or my.Aerial_FlyingSpeed_Alerted
	local moveDown = false -- Used by aquatic NPCs only, forces them to move down
	if my.MovementType == VJ_MOVETYPE_AQUATIC then
		-- If NOT Completely submerged
		if self:WaterLevel() < 3 then
			my.AA_StopMoving(self)
			moveDown = true
			if self:WaterLevel() == 0 then
				return
			end
		end
		moveSpeed = (moveType == "Calm" and my.Aquatic_SwimmingSpeed_Calm) or my.Aquatic_SwimmingSpeed_Alerted
	end
	
	local debug = my.VJ_DEBUG
	extra = extra or {}
	
	-- Movement Calculations
	local myPos = self:GetPos()
	local myMaxs = self:OBBMaxs():Length()
	local tr_endpos;
	if moveDown then
		tr_endpos = myPos + self:GetUp() * -(myMaxs + math.random(100, 150))
	else
		local dist = myMaxs + math.random(my.AA_MinWanderDist, my.AA_MinWanderDist + 150)
		tr_endpos = myPos + self:GetForward() * (math.random(1, 2) == 1 and -dist or dist) + self:GetRight() * (math.random(1, 2) == 1 and -dist or dist) + self:GetUp() * (math.random(1, 2) == 1 and -dist or dist)
	end
	local trFilter = {self, "phys_bone_follower"}
	local tr = util.TraceLine({start = myPos, endpos = tr_endpos, filter = trFilter})
	local finalPos = tr.HitPos
	//PrintTable(tr)
	-- If we aren't being forced to move down, then make sure we limit how close we get to the ground!
	if extra.IgnoreGround != true and !moveDown and my.MovementType == VJ_MOVETYPE_AERIAL then
		local tr_check = util.TraceLine({start = finalPos, endpos = finalPos + Vector(0, 0, -my.AA_GroundLimit), filter = trFilter})
		if debug then
			VJ.DEBUG_Print(self, "AA_IdleWander", "checking ground...")
			debugoverlay.Box(finalPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, VJ.COLOR_WHITE)
			debugoverlay.Box(tr_check.HitPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, Color(255, 0, 255))
		end
		-- If it hit the world, then we are too close to the ground, replace "tr" with a new position!
		if tr_check.HitWorld then
			if debug then VJ.DEBUG_Print(self, "AA_IdleWander", "Ground Hit!", tr_check.HitPos:Distance(finalPos)) end
			tr_endpos.z = myPos.z + my.AA_GroundLimit
			tr = util.TraceLine({start = myPos, endpos = tr_endpos, filter = trFilter})
			finalPos = tr.HitPos
		end
	end
	
	if debug then
		util.ParticleTracerEx("Weapon_Combine_Ion_Cannon_Beam", tr.StartPos, finalPos, false, self:EntIndex(), 0)
		ParticleEffect("vj_impact_dirty", finalPos, defAng, self)
		debugoverlay.Box(finalPos, Vector(-2, -2, -2), Vector(2, 2, 2), 5, VJ.COLOR_CYAN)
	end
	
	local currentSpeed = self:GetVelocity():Length()
	my.AA_CurrentMoveMaxSpeed = moveSpeed
	if my.AA_MoveAccelerate > 0 then moveSpeed = Lerp(FrameTime() * my.AA_MoveAccelerate, currentSpeed, moveSpeed) end
	
	-- Set the velocity
	local velPos = finalPos - myPos
		velPos:Normalize()
		velPos:Mul(moveSpeed)
	local velTime = math.sqrt((finalPos.x - myPos.x)^2 + (finalPos.y - myPos.y)^2) / math.max((currentSpeed + my.AA_CurrentMoveMaxSpeed) * 0.5, 1)
	if my.AA_MoveDecelerate > 1 then
		velTime = velTime + (1 / my.AA_MoveDecelerate)
	end
	local velTimeCur = CurTime() + velTime
	if velTimeCur == velTimeCur then -- Check for NaN
		my.AA_CurrentMoveTime = velTimeCur
		//my.NextIdleTime = velTimeCur
	end
	if extra.FaceDest != false and my.CanTurnWhileMoving then
		my.SetTurnTarget(self, finalPos, velTime)
		//my.AA_CurrentTurnAng = self:GetTurnAngle((finalPos - tr.StartPos):Angle())
		//self:SetLocalAngularVelocity(self:GetTurnAngle((finalPos-tr.StartPos):Angle()))
	end
	my.AA_CurrentMoveType = 1
	my.AA_CurrentMovePos = finalPos
	my.AA_CurrentMovePosDir = finalPos - myPos
	my.AA_CurrentMoveDist = -1
	self:SetLocalVelocity(velPos)
	
	-- Animations
	if playAnim != false then
		if my.AA_CurrentMoveAnimType != moveType then
			my.AA_CurrentMoveAnim = false
			my.AA_CurrentMoveAnimType = moveType
		end
	else
		my.AA_CurrentMoveAnim = -1
	end
end

--[[---------------------------------------------------------
	Makes the NPC chase its current enemy (If it has one)
		- playAnim = Should it play movement animation? | DEFAULT: true
		- moveType = Type of movement animation it should do | DEFAULT: "Alert"
-----------------------------------------------------------]]
function ENT:AA_ChaseEnemy(playAnim, moveType)
	local my = fGetTable(self)
	if my.Dead or (my.NextChaseTime > CurTime()) then return false end
	local ene = self:GetEnemy()
	if !IsValid(ene) then return false end
	my.AA_MoveTo(self, ene, playAnim != false, moveType or "Alert", {FaceDestTarget = true, ChaseEnemy = true})
end

--[[---------------------------------------------------------
	Internal function, handles the movement animations
-----------------------------------------------------------]]
local badACTs = {[ACT_WALK] = true, [ACT_WALK_AIM] = true, [ACT_RUN] = true, [ACT_RUN_AIM] = true}
-- Activities that should be played as sequences otherwise the engine will override it and set it back to idle | Issue: https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/game/server/ai_basenpc.cpp#L3023
--
function ENT:AA_MoveAnimation()
	-- NOTE: Unique condition used for directional flying animations in TranslateActivity:
		--  if "AA_CurrentMoveAnim" is current sequence AND current activity is not a sequence AND translated activity does not equal current sequence's activity
	local my = fGetTable(self)
	local curSeq = self:GetSequence()
	local curACT = self:GetActivity()
	local curTime = CurTime()
	if ((curTime > my.AA_NextMoveAnimTime) or (curSeq != my.AA_CurrentMoveAnim or (curACT != ACT_DO_NOT_DISTURB and self:GetSequenceActivity(curSeq) != self:TranslateActivity(curACT)))) and !my.IsBusy(self, "Activities") then
		local chosenAnim = false
		if my.AA_CurrentMoveAnimType == "Calm" then
			chosenAnim = (my.MovementType == VJ_MOVETYPE_AQUATIC and my.Aquatic_AnimTbl_Calm) or my.Aerial_AnimTbl_Calm
		elseif my.AA_CurrentMoveAnimType == "Alert" then
			chosenAnim = (my.MovementType == VJ_MOVETYPE_AQUATIC and my.Aquatic_AnimTbl_Alerted) or my.Aerial_AnimTbl_Alerted
		end
		chosenAnim = VJ.PICK(chosenAnim)
		local _, animDur = my.PlayAnim(self, chosenAnim, false, 0, false, 0, {AlwaysUseSequence = badACTs[chosenAnim] or false})
		my.AA_CurrentMoveAnim = self:GetActivity() == ACT_DO_NOT_DISTURB and self:GetSequence() or self:GetIdealSequence() -- In case we played a non-sequence
		my.AA_NextMoveAnimTime = curTime + animDur -- animDur will always be accurate
	end
end