// MSU dispatches both callbacks even for a rejected use. Only report a
// completed AP debit. A miss still spends AP. No queries or changes to AI.
this.necro_training_observer <- this.inherit("scripts/skills/skill", {
	m = { BeforeAP = null, ActionName = null },

	function create()
	{
		this.m.ID = "effects.necro_training_observer";
		this.m.Name = "Training log";
		this.m.Type = this.Const.SkillType.Special;
		this.m.Order = this.Const.SkillOrder.Last;
		this.m.IsHidden = true;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsSerialized = false;
	}

	function onBeforeAnySkillExecuted(_skill, _targetTile, _targetEntity, _forFree)
	{
		if (_forFree) return;
		this.m.BeforeAP = null;
		if (_skill == null || this.getContainer() == null) return;
		local actor = this.getContainer().getActor();
		if (actor == null || !actor.isAlive()) return;
		this.m.ActionName = _skill.getName();
		this.m.BeforeAP = actor.getActionPoints();
	}

	function onAnySkillExecuted(_skill, _targetTile, _targetEntity, _forFree)
	{
		if (_forFree || this.m.BeforeAP == null) return;
		local before = this.m.BeforeAP;
		this.m.BeforeAP = null;
		try
		{
			local scene = ::NecroTraining.current();
			if (scene == null || this.getContainer() == null) return;
			local actor = this.getContainer().getActor();
			if (actor == null || !actor.isAlive()) return;
			local spent = before - actor.getActionPoints();
			if (spent > 0)
				scene.say(actor.getName() + " - " + this.m.ActionName + " (" + spent + " AP)");
		}
		catch (e) { ::logWarning("[NecroTraining] Action report: " + e); }
	}
});
