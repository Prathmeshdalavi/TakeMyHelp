package com.takemyhelp.backend.modules.admin.service;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.takemyhelp.backend.common.audit.Audit;
import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.common.util.PhoneNumbers;

/** The numbers the office has approved for worker sign-up. */
@Service
public class ExpertWhitelistService {

	private final Db db;
	private final Audit audit;

	public ExpertWhitelistService(Db db, Audit audit) {
		this.db = db;
		this.audit = audit;
	}

	public List<Map<String, Object>> list() {
		return db.json("SELECT right(phone_e164, 10) AS phone, name, note, created_at AS \"addedAt\", "
				+ "used_at AS \"usedAt\" FROM expert_whitelist ORDER BY created_at DESC");
	}

	@Transactional
	public void add(UUID actor, String phone, String name, String note) {
		String e164 = PhoneNumbers.toE164(phone);
		int added = db.update("INSERT INTO expert_whitelist (phone_e164, name, note, added_by) VALUES (?, ?, ?, ?) "
				+ "ON CONFLICT (phone_e164) DO NOTHING", e164, blankToNull(name), blankToNull(note), actor);
		if (added == 0) {
			throw new ApiException(ErrorCode.CONFLICT, "This number is already on the list");
		}
		audit.record(actor, "EXPERT_WHITELIST_ADD", "expert_whitelist", e164, null);
	}

	@Transactional
	public void remove(UUID actor, String phone) {
		String e164 = PhoneNumbers.toE164(phone);
		if (db.update("DELETE FROM expert_whitelist WHERE phone_e164 = ?", e164) == 0) {
			throw new ApiException(ErrorCode.NOT_FOUND, "This number is not on the list");
		}
		audit.record(actor, "EXPERT_WHITELIST_REMOVE", "expert_whitelist", e164, null);
	}

	private static String blankToNull(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}
}
