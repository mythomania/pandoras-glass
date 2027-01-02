-- A WorkerPool (worker_pool) that starts work strictly in the order in which it was added: work that needs few resource units doesn't overtake work
-- that waits for more of them.
local results = require("results")
local worker_pool = require("worker_pool")

local M = {}

-- running_work_operation: nil while start_on_worker hasn't returned.
-- is_work_over: The callback was called, or is about to be.
--: function QueuedWork(W, R) return { requested_work = worker_pool.PooledWork(W, R), work_callback = results.ResultCallback(R), worker_exit_count = Number, is_work_canceled = Boolean, is_work_over = Boolean, running_work_operation = Optional(results.Operation) } end
--: function PoolMember(W, R) return { member_worker = W, current_work = Optional(QueuedWork(W, R)) } end

function M.create_fifo_worker_pool(options)
	--: is(options, worker_pool.WorkerPoolOptions(W))
	--: returns(worker_pool.WorkerPool(W, R))
	local event_loop = options.pool_event_loop
	-- retried_work comes before waiting_work, whose items before next_waiting_index have been started.
	local retried_work, waiting_work, next_waiting_index, members = {}, {}, 1, {}
	--: is(retried_work, List(QueuedWork(W, R))); is(waiting_work, Map(Number, QueuedWork(W, R))); is(members, List(PoolMember(W, R)))
	local waiting_count, max_workers, max_units, is_closed, is_starting = 0, 1, 0, false, false
	local start_waiting_work = nil --: is(start_waiting_work, Optional(Function({}, {})))

	local function schedule_start()
		--: returns()
		event_loop.schedule(function() if start_waiting_work then start_waiting_work() end end, event_loop.now_ms())
	end
	local function finish_work(queued_work, result)
		--: is(queued_work, QueuedWork(W, R)); is(result, results.Result(R))
		--: returns()
		queued_work.is_work_over = true
		queued_work.work_callback(result)
	end
	local function remove_member(member)
		--: is(member, PoolMember(W, R))
		--: returns()
		for i = #members, 1, -1 do if members[i] == member then table.remove(members, i) end end
	end
	-- Returns the next work that isn't canceled, and a function that takes it out of its queue.
	local function find_next_work()
		--: returns(Optional(QueuedWork(W, R)), Function({}, {}))
		while retried_work[1] and retried_work[1].is_work_over do table.remove(retried_work, 1) end
		local retried = retried_work[1]
		if retried then return retried, function() table.remove(retried_work, 1) end end
		while next_waiting_index <= waiting_count do
			local waiting = waiting_work[next_waiting_index]
			if waiting and not waiting.is_work_over then return waiting, function()
				waiting_work[next_waiting_index] = nil
				next_waiting_index = next_waiting_index + 1
			end end
			waiting_work[next_waiting_index] = nil
			next_waiting_index = next_waiting_index + 1
		end
		return nil, function() end
	end
	local function start_work(member, queued_work)
		--: is(member, PoolMember(W, R)); is(queued_work, QueuedWork(W, R))
		--: returns()
		member.current_work = queued_work
		local function on_result(result)
			--: is(result, results.Result(R))
			-- Also false if the worker ended by itself and the work runs on another one.
			if member.current_work ~= queued_work then return end
			member.current_work, queued_work.running_work_operation = nil, nil
			finish_work(queued_work, result)
			schedule_start()
		end
		--: is(on_result, results.ResultCallback(R))
		local operation = queued_work.requested_work.start_on_worker(member.member_worker, on_result)
		if member.current_work ~= queued_work then return end
		queued_work.running_work_operation = operation
		if queued_work.is_work_canceled then operation.cancel() end
	end
	local function create_member()
		--: returns(Optional(PoolMember(W, R)), Optional(String))
		local member = nil --: is(member, Optional(PoolMember(W, R)))
		local worker, error_message = options.create_worker(function(exit_error_message)
			local ended_member = member
			if not ended_member then return end
			member = nil
			local queued_work = ended_member.current_work
			ended_member.current_work = nil
			remove_member(ended_member)
			options.close_worker(ended_member.member_worker)
			if queued_work then
				queued_work.running_work_operation = nil
				local clean_up = queued_work.requested_work.clean_up_after_worker_exit
				if clean_up then clean_up() end
				queued_work.worker_exit_count = queued_work.worker_exit_count + 1
				if queued_work.is_work_canceled then finish_work(queued_work, { discriminator = "stopped" })
				elseif queued_work.worker_exit_count < 2 then retried_work[#retried_work + 1] = queued_work
				else finish_work(queued_work, results.failed("the process that does it ended: " .. exit_error_message)) end
			end
			schedule_start()
		end)
		if not worker then return nil, error_message end
		local new_member = { member_worker = worker, current_work = nil } --: is(new_member, PoolMember(W, R))
		member = new_member
		members[#members + 1] = new_member
		return new_member, nil
	end

	start_waiting_work = function()
		--: returns()
		-- start_on_worker can report a result immediately, and a callback can add work.
		if is_starting then return end
		is_starting = true
		while true do
			local next_work, take_next_work = find_next_work()
			local busy_count, used_units, idle_member = 0, 0, nil --: is(idle_member, Optional(PoolMember(W, R)))
			for _, member in ipairs(members) do
				local current_work = member.current_work
				if current_work then busy_count, used_units = busy_count + 1, used_units + (current_work.requested_work.resource_units or max_units) else idle_member = member end
			end
			if is_closed and busy_count == 0 then
				for _, member in ipairs(members) do options.close_worker(member.member_worker) end
				members = {}
			end
			if not next_work then break end
			if busy_count == 0 then max_workers, max_units = options.get_worker_capacity() end
			if busy_count > 0 and used_units + (next_work.requested_work.resource_units or max_units) > max_units then break end
			local start_error = nil --: is(start_error, Optional(String))
			if not idle_member then
				if #members >= math.max(1, max_workers) then break end
				idle_member, start_error = create_member()
			end
			if idle_member then
				take_next_work()
				start_work(idle_member, next_work)
			elseif busy_count > 0 then
				-- The workers that are running continue.
				options.log_worker_start_failure("cannot start another worker: " .. (start_error or "unknown error"))
				break
			else
				take_next_work()
				finish_work(next_work, results.failed("the process that does it can't be started: " .. (start_error or "unknown error")))
			end
		end
		is_starting = false
	end

	local function cancel_work(queued_work)
		--: is(queued_work, QueuedWork(W, R))
		--: returns()
		if queued_work.is_work_over or queued_work.is_work_canceled then return end
		queued_work.is_work_canceled = true
		for _, member in ipairs(members) do
			if member.current_work == queued_work then
				local operation = queued_work.running_work_operation
				if operation then operation.cancel() end
				return
			end
		end
		-- It waits.
		queued_work.is_work_over = true
		results.deliver_later(event_loop, queued_work.work_callback, { discriminator = "stopped" })
	end
	return {
		run_on_pooled_worker = function(work, callback)
			local queued_work = { requested_work = work, work_callback = callback, worker_exit_count = 0, is_work_canceled = false, is_work_over = false, running_work_operation = nil } --: is(queued_work, QueuedWork(W, R))
			waiting_count = waiting_count + 1
			waiting_work[waiting_count] = queued_work
			if is_closed then cancel_work(queued_work) else schedule_start() end
			return { cancel = function() cancel_work(queued_work) end }
		end,
		close_worker_pool = function()
			if is_closed then return end
			is_closed = true
			for _, queued_work in ipairs(retried_work) do cancel_work(queued_work) end
			for i = next_waiting_index, waiting_count do
				local queued_work = waiting_work[i]
				if queued_work then cancel_work(queued_work) end
			end
			local running_work = {} --: is(running_work, List(QueuedWork(W, R)))
			for _, member in ipairs(members) do running_work[#running_work + 1] = member.current_work end
			for _, queued_work in ipairs(running_work) do cancel_work(queued_work) end
			schedule_start()
		end,
	}
end

return M
