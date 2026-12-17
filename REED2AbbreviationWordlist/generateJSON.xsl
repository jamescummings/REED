<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    xpath-default-namespace="http://www.tei-c.org/ns/1.0"
    exclude-result-prefixes="#all">

    <!--
        Converts abbreviations-wordlist.xml (the TEI dictionary produced by
        generateAbbreviationList.xsl) into abbr.json, the data file that abbr.html
        loads into its DataTable.

        Run with (Saxon-HE 10 or later):
            saxon -s:abbreviations-wordlist.xml -xsl:generateJSON.xsl -o:abbr.json
        or just use ./build.sh

        OUTPUT FORMAT
        The JSON deliberately contains DATA ONLY, no HTML: abbr.html builds the markup.
        (An earlier version of this stylesheet serialized <a> and <span> markup into
        every cell, which made 70% of the file out of repeated link boilerplate.)

        {
          "meta": {
            "date":        "2026-09-06",   date from the TEI header
            "forms":       11735,          number of entries (distinct abbreviated forms)
            "instances":   51628,          total attestations (sum of all frequencies)
            "languages":   5,
            "collections": 10
          },
          "data": [
            {
              "id":         "eng-2599",
              "language":   "English",
              "expansion":  ["It", ["e"], "m"],
              "frequency":  1358,
              "references": [["hamps-ridp224018304", 2], ["yksnr-ridp267065096", 1]]
            }, ...
          ]
        }

        expansion   the word as attested, as a list of segments in reading order. A plain
                    string is letters the scribe actually wrote; a one-element array
                    (["e"]) is letters supplied by the editors to expand the
                    abbreviation (the TEI <ex> element). So ["It", ["e"], "m"] is
                    "Item" written "Itm". Joining all the segments gives the expanded
                    word; joining only the plain strings gives the word as written.
        references  one [record-id, count] pair per REED record in which the form
                    occurs, in order of first appearance. The count is how many times
                    the form occurs in that record, so the counts add up to frequency.
                    The record URL is https://ereed.org/records/{record-id}/
    -->
    <xsl:output method="text" encoding="UTF-8"/>

    <xsl:variable name="lang-labels" as="map(xs:string, xs:string)" select="
        map {
        'ang': 'Old English',
        'eng': 'English',
        'enm': 'Middle English',
        'lat': 'Latin',
        'fro': 'Old French',
        'fra': 'French',
        'frm': 'Middle French',
        'ita': 'Italian',
        'und': 'Undetermined-language'
        }"/>

    <xsl:template match="/">

        <!-- Construct a sequence of maps, one for each entry -->
        <xsl:variable name="entries" as="map(*)*">
            <xsl:for-each select="//entry">

                <!-- Expansion: text the scribe wrote as strings, <ex> content as one-member
                     arrays. Whitespace-only text nodes are indentation left over from
                     serializing the TEI file, never part of a word, so they are dropped. -->
                <xsl:variable name="segments" as="item()*">
                    <xsl:for-each select="form/orth/node()">
                        <xsl:choose>
                            <xsl:when test="self::ex">
                                <xsl:sequence select="[replace(string(.), '\s+', ' ')]"/>
                            </xsl:when>
                            <xsl:when test="self::text()[normalize-space()]">
                                <xsl:sequence select="string(.)"/>
                            </xsl:when>
                        </xsl:choose>
                    </xsl:for-each>
                </xsl:variable>

                <!-- References: one [record-id, count] pair per distinct record, in order
                     of first appearance. -->
                <xsl:variable name="refs" as="array(*)*">
                    <xsl:for-each-group select="cit/ref" group-by="string(.)">
                        <xsl:sequence select="[string(current-grouping-key()), count(current-group())]"/>
                    </xsl:for-each-group>
                </xsl:variable>

                <xsl:map>
                    <xsl:map-entry key="'id'" select="string(@xml:id)"/>

                    <xsl:variable name="code" select="string(@xml:lang)"/>
                    <xsl:map-entry key="'language'" select="($lang-labels($code), $code)[1]"/>

                    <xsl:map-entry key="'expansion'" select="array { $segments }"/>

                    <xsl:map-entry key="'frequency'" select="xs:integer(usg[@type = 'frequency'])"/>

                    <xsl:map-entry key="'references'" select="array { $refs }"/>
                </xsl:map>
            </xsl:for-each>
        </xsl:variable>

        <!-- DataTables expects a JSON object with a root "data" array; "meta" is ours -->
        <xsl:variable name="json-output" as="map(*)" select="
            map {
                'meta': map {
                    'date': string((//publicationStmt/date/@when)[1]),
                    'forms': count(//entry),
                    'instances': sum(//entry/usg[@type = 'frequency']/xs:integer(.)),
                    'languages': count(distinct-values(//entry/@xml:lang)),
                    'collections': count(//sourceDesc//listBibl/bibl)
                },
                'data': array { $entries }
            }"/>

        <xsl:value-of select="serialize($json-output, map{'method': 'json'})"/>
    </xsl:template>

</xsl:stylesheet>
