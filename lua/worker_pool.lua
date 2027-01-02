-- Runs work on several workers at a time, such as converting files in processes. Workers are started when they are needed and reused.
--
-- The type variable W stands for a worker, which does one thing at a time, and R for the result of the work.
local results = require("results")

-- resource_units: How much of the limited resource the work takes while it runs, such as the pixels of an image for memory. nil if unknown: then
-- nothing else runs at the same time.
-- start_on_worker(worker, callback): Called again on another worker if the first one ends by itself. The callback can be called before this returns.
-- clean_up_after_worker_exit(): Called each time a worker ended by itself during this work, for example to remove a partial file. nil if there is
-- nothing to do.
--: function PooledWork(W, R) return { resource_units = Optional(Number), start_on_worker = Function({ W, results.ResultCallback(R) }, { results.Operation }), clean_up_after_worker_exit = Optional(Function({}, {})) } end
-- create_worker(on_worker_exit): Starts a worker, or returns nil and the error message. on_worker_exit(error_message): To be called, later, if the
-- worker ends by itself.
-- get_worker_capacity(): Returns how many workers may work at a time (at least 1 is used), and how many resource units their work may have in total.
-- Work with more units than that runs alone. Called while no worker is working, so that what the workers use themselves isn't subtracted.
--: function WorkerPoolOptions(W) return { pool_event_loop = results.EventLoop, create_worker = Function({ Function({ String }, {}) }, { Optional(W), Optional(String) }), close_worker = Function({ W }, {}), get_worker_capacity = Function({}, { Number, Number }), log_worker_start_failure = Function({ String }, {}) } end
--: is_data_type(PooledWork); is_data_type(WorkerPoolOptions)
local WorkerPool = {} --: is_interface(WorkerPool(W, R))
-- Starts work in the order of the calls. If the worker ends by itself, the work is tried once more, because the worker may have been killed from
-- outside, for example to free memory.
function WorkerPool.run_on_pooled_worker(pooled_work, on_pooled_work_result)
	--: is(pooled_work, PooledWork(W, R)); is(on_pooled_work_result, results.ResultCallback(R))
	--: returns(results.Operation)
end
-- Cancels all work, and closes the workers once none is working. Work that is added afterwards is canceled.
function WorkerPool.close_worker_pool()
	--: returns()
end

return { WorkerPool = WorkerPool }
