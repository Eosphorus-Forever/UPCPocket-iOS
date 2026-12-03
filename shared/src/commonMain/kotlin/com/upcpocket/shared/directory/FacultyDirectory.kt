package com.upcpocket.shared.directory

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class FacultyProfile internal constructor(
    val facultyId: String,
    val name: String,
    val pinyin: String = "",
    val initials: String = "",
    val department: String = "",
    val title: String = "",
    val officialProfileUrl: String? = null,
)

@Serializable
data class FacultyCollege internal constructor(
    val collegeId: String,
    val collegeName: String,
    val shortName: String,
    val officialRosterUrl: String,
    val faculty: List<FacultyProfile>,
)

data class FacultyMatch internal constructor(val college: FacultyCollege, val person: FacultyProfile)

@Serializable
private data class FacultyCatalog(
    val schemaVersion: Int,
    val checkedOn: String,
    val colleges: List<FacultyCollege>,
)

class FacultyDirectory private constructor(
    val checkedOn: String,
    val colleges: List<FacultyCollege>,
) {
    fun search(collegeId: String?, keyword: String): List<FacultyMatch> {
        val terms = keyword.trim().lowercase().split(Regex("\\s+")).filter { it.isNotEmpty() }
        return colleges.asSequence()
            .filter { collegeId == null || it.collegeId == collegeId }
            .flatMap { college -> college.faculty.asSequence().map { FacultyMatch(college, it) } }
            .filter { match -> terms.isEmpty() || matches(match, terms) }
            .toList()
    }

    private fun matches(match: FacultyMatch, terms: List<String>): Boolean {
        val (college, person) = match
        val searchable = listOf(
            person.name, person.pinyin, person.initials, person.department, person.title,
            college.collegeName, college.shortName,
        ).joinToString(" ").lowercase()
        return terms.all { it in searchable }
    }

    companion object {
        private val officialUrl = Regex("https://(?:[a-zA-Z0-9-]+\\.)+upc\\.edu\\.cn(?:/[^\\s]*)?")
        private val date = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")

        fun parse(raw: String): FacultyDirectory? = try {
            val catalog = Json.decodeFromString<FacultyCatalog>(raw)
            val colleges = catalog.colleges
            val people = colleges.flatMap { it.faculty }
            require(catalog.schemaVersion == 1 && catalog.checkedOn.matches(date) && colleges.isNotEmpty())
            require(colleges.map { it.collegeId }.distinct().size == colleges.size)
            require(colleges.all {
                it.collegeId.isNotBlank() && it.collegeName.isNotBlank() && it.shortName.isNotBlank() &&
                    it.officialRosterUrl.matches(officialUrl)
            })
            require(people.isNotEmpty() && people.map { it.facultyId }.distinct().size == people.size)
            require(people.all {
                it.facultyId.isNotBlank() && it.name.isNotBlank() &&
                    (it.officialProfileUrl?.matches(officialUrl) != false)
            })
            FacultyDirectory(catalog.checkedOn, colleges)
        } catch (_: IllegalArgumentException) {
            null
        }
    }
}
