-- What the person turns on and off by an action each, where only the one that changes something is offered, with or without a window.
--
--   ActionSwitch: turns_on, turns_off: the ids of the two actions. is_turned_on(), asked each time they're offered. change_to(is_on) -> what is said to the person
--: ActionSwitch = { turns_on = String, turns_off = String, is_turned_on = Function({}, { Boolean }), change_to = Function({ Boolean }, { String }) }
--: is_data_type(ActionSwitch)

return {}
