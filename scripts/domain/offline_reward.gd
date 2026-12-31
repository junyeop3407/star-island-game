class_name OfflineReward
extends RefCounted

const MAX_SECONDS: int = 8 * 60 * 60
const REWARD_FRACTION: float = 0.5


static func elapsed_seconds(now: int, saved_at: Variant) -> int:
	if not (saved_at is int or saved_at is float):
		return 0
	# JSON numbers may be floats. Reject fractions and values outside int64 before converting.
	if saved_at is float and (not is_finite(saved_at) or saved_at >= 9223372036854775808.0 \
			or floorf(saved_at) != saved_at):
		return 0
	if saved_at <= 0:
		return 0
	var saved_second: int = int(saved_at)
	return now - saved_second if now > saved_second else 0


static func amount(seconds: int, rate_per_second: float) -> float:
	if seconds <= 0 or rate_per_second <= 0.0:
		return 0.0
	return mini(seconds, MAX_SECONDS) * REWARD_FRACTION * rate_per_second
