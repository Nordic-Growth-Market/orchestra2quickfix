<?xml version="1.0" encoding="UTF-8"?>
<!--
Copyright (c) 2026 Nordic Growth Market NGM AB

Permission is hereby granted, free of charge, to any person obtaining
a copy of this software and associated documentation files (the
"Software"), to deal in the Software without restriction, including
without limitation the rights to use, copy, modify, merge, publish,
distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to
the following conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
-->
<!--

This XSLT generates QuickFIX data dictionary files from FIX Orchestra.

Set parameter 'target' to 'app' or 'transport' for only application level (FIX) or transport level (FIXT) content.

EXAMPLE:
xsltproc - -string-param target transport orchestra2quickfix.xslt custom-orchestra.xml > Custom.FIXT11.xml
xsltproc - -string-param target app       orchestra2quickfix.xslt custom-orchestra.xml > Custom.FIXLatest.xml

Messages with category 'Session' are treated as transport level content. Everything else is application level.
Components, groups and fields are checked for reachability from any of the messages.

-->
<xsl:stylesheet version="1.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:fixr="http://fixprotocol.io/2020/orchestra/repository"
                exclude-result-prefixes="fixr">



  <!-- default output format -->
  <xsl:output method="xml" encoding="UTF-8" omit-xml-declaration="yes" indent="yes"/>
  <xsl:strip-space elements="*"/>

  <!-- Parameters -->
  <xsl:param name="target"/><!-- app or transport -->
  <xsl:param name="major"><xsl:choose>
    <xsl:when test="$target = 'transport'">1</xsl:when>
    <xsl:otherwise>Latest</xsl:otherwise>
  </xsl:choose></xsl:param>
  <xsl:param name="minor"><xsl:if test="$target = 'transport'">1</xsl:if></xsl:param>
  <xsl:param name="servicepack"/>
  <xsl:param name="extensionpack"/>
  <xsl:param name="sessioncategory" select="'Session'"/>
  <xsl:param name="reachability" select="'true'"/><!-- Set to 'false' to disable reachability check, which may be expensive on large specs -->

  <!-- Root - it all starts here -->
  <xsl:template match="/fixr:repository">
    <fix>
      <xsl:if test="$target = 'transport'"><xsl:attribute name="type">FIXT</xsl:attribute></xsl:if>
      <xsl:attribute name="major"><xsl:value-of select="$major"/></xsl:attribute>
      <xsl:if test="$minor != ''"><xsl:attribute name="minor"><xsl:value-of select="$minor"/></xsl:attribute></xsl:if>
      <xsl:if test="$servicepack != ''"><xsl:attribute name="servicepack"><xsl:value-of select="$servicepack"/></xsl:attribute></xsl:if>
      <xsl:if test="$extensionpack != ''"><xsl:attribute name="extensionpack"><xsl:value-of select="$extensionpack"/></xsl:attribute></xsl:if>
      <header>
        <xsl:if test="$target != 'app'">
          <xsl:apply-templates select="fixr:components/fixr:component[@name='StandardHeader']/*"/>
        </xsl:if>
      </header>
      <trailer>
        <xsl:if test="$target != 'app'">
          <xsl:apply-templates select="fixr:components/fixr:component[@name='StandardTrailer']/*"/>
        </xsl:if>
      </trailer>
      <messages>
        <xsl:apply-templates select="fixr:messages/fixr:message"/>
      </messages>
      <components>
        <xsl:apply-templates select="fixr:components/fixr:component[@name!='StandardHeader' and @name!='StandardTrailer']"/>
        <xsl:apply-templates select="fixr:groups/fixr:group"/>
      </components>
      <fields>
        <xsl:apply-templates select="fixr:fields/fixr:field"/>
        <!-- QuickFIX/J uses ApplVerID to validate values in DefaultApplVerID, and hence requires this field to exist. -->
        <xsl:if test="$target != 'app' and not(fixr:fields/fixr:field[@id='1128'])">
          <field number="1128" name="ApplVerID" type="STRING">
            <value enum="10" description="FIXLatest"/>
          </field>
        </xsl:if>
      </fields>
    </fix>
  </xsl:template>

  <!-- skip text -->
  <xsl:template match="text()"/>

  <!-- fieldRef in any context emits field (ref) -->
  <xsl:template match="fixr:fieldRef">
    <field>
      <xsl:variable name="id" select="@id"/>
      <xsl:attribute name="name"><xsl:value-of select="//fixr:field[@id=$id]/@name"/></xsl:attribute>
      <xsl:attribute name="required">
          <xsl:choose>
            <xsl:when test="@presence = 'required'">Y</xsl:when>
            <xsl:otherwise>N</xsl:otherwise>
          </xsl:choose>
      </xsl:attribute>
    </field>
  </xsl:template>

  <!-- componentRef in any context emits component (ref) -->
  <xsl:template match="fixr:componentRef">
    <xsl:variable name="id" select="@id"/>
    <xsl:variable name="name"><xsl:value-of select="//fixr:component[@id=$id]/@name"/></xsl:variable>
    <xsl:variable name="required">
      <xsl:choose>
        <xsl:when test="@presence = 'required'">Y</xsl:when>
        <xsl:otherwise>N</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="$name!='StandardHeader' and $name!='StandardTrailer'">
        <component name="{$name}" required="{$required}"/>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

  <!-- component emits component (definition) -->
  <xsl:template match="fixr:component">
    <xsl:variable name="reachable">
      <xsl:call-template name="reachableFromMessages">
        <xsl:with-param name="targetType" select="'C'"/>
        <xsl:with-param name="targetId" select="@id"/>
      </xsl:call-template>
    </xsl:variable>
    <xsl:if test="$reachable='true'">
      <component name="{@name}">
        <xsl:apply-templates/>
      </component>
    </xsl:if>
  </xsl:template>

  <!-- groupRef in any context emits component (ref) -->
  <xsl:template match="fixr:groupRef">
    <xsl:variable name="id" select="@id"/>
    <xsl:variable name="name"><xsl:value-of select="//fixr:group[@id=$id]/@name"/></xsl:variable>
    <xsl:variable name="required">
      <xsl:choose>
        <xsl:when test="@presence = 'required'">Y</xsl:when>
        <xsl:otherwise>N</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <component name="{$name}" required="{$required}"/>
  </xsl:template>

  <!-- repeating group emits component definition, with group for the numInGroup -->
  <xsl:template match="fixr:group[fixr:numInGroup]">
    <xsl:variable name="reachable">
      <xsl:call-template name="reachableFromMessages">
        <xsl:with-param name="targetType" select="'G'"/>
        <xsl:with-param name="targetId" select="@id"/>
      </xsl:call-template>
    </xsl:variable>
    <xsl:if test="$reachable='true'">
      <component name="{@name}">
        <xsl:variable name="id" select="@id"/>
        <xsl:variable name="noid" select="fixr:numInGroup/@id"/>
        <xsl:variable name="noname"><xsl:value-of select="//fixr:field[@id=$noid]/@name"/></xsl:variable>
        <group name="{$noname}">
          <xsl:attribute name="required">
            <xsl:choose>
              <xsl:when test="//fixr:groupRef[@id=$id and @presence='required']">Y</xsl:when>
              <xsl:otherwise>N</xsl:otherwise>
            </xsl:choose>
          </xsl:attribute>
          <xsl:apply-templates/>
        </group>
      </component>
    </xsl:if>
  </xsl:template>

  <!-- non-repeating group emits component definition -->
  <xsl:template match="fixr:group">
    <xsl:variable name="reachable">
      <xsl:call-template name="reachableFromMessages">
        <xsl:with-param name="targetType" select="'G'"/>
        <xsl:with-param name="targetId" select="@id"/>
      </xsl:call-template>
    </xsl:variable>
    <xsl:if test="$reachable='true'">
      <component name="{@name}">
        <xsl:apply-templates/>
      </component>
    </xsl:if>
  </xsl:template>

  <!-- message emits message definition -->
  <xsl:template match="fixr:message">
    <xsl:variable name="msgcat">
      <xsl:choose>
        <xsl:when test="@category=$sessioncategory">admin</xsl:when>
        <xsl:otherwise>app</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:if test="$target = '' or
          ($target='transport' and @category=$sessioncategory)
           or ($target='app'   and not(@category=$sessioncategory))">
      <message name="{@name}" msgtype="{@msgType}" msgcat="{$msgcat}">
        <xsl:apply-templates/>
      </message>
    </xsl:if>
  </xsl:template>

  <!-- field emits field definition -->
  <xsl:template match="fixr:field">
    <xsl:variable name="reachable">
      <xsl:call-template name="reachableFromMessages">
        <xsl:with-param name="targetType" select="'F'"/>
        <xsl:with-param name="targetId" select="@id"/>
      </xsl:call-template>
    </xsl:variable>
    <xsl:if test="$reachable='true'">
      <xsl:variable name="type"><xsl:value-of select="@type"/></xsl:variable>
      <xsl:variable name="qtype">
        <xsl:call-template name="type"><xsl:with-param name="type" select="$type"/></xsl:call-template>
      </xsl:variable>
      <field number="{@id}" name="{@name}" type="{$qtype}">
        <xsl:apply-templates select="//fixr:codeSet[@name=$type]/*"/>
      </field>
    </xsl:if>
  </xsl:template>

  <!-- codeSet code emits value, used within field definitions -->
  <xsl:template match="fixr:code">
    <value enum="{@value}" description="{@name}"/>
  </xsl:template>

  <!-- Helper to translate FIX type to QuickFIX type -->
  <xsl:template name="type">
    <xsl:param name="type"/>
    <xsl:choose>
      <xsl:when test="$type = 'Amt'"                >AMT</xsl:when>
      <xsl:when test="$type = 'Boolean'"            >BOOLEAN</xsl:when>
      <xsl:when test="$type = 'char'"               >CHAR</xsl:when>
      <xsl:when test="$type = 'Country'"            >COUNTRY</xsl:when>
      <xsl:when test="$type = 'Currency'"           >CURRENCY</xsl:when>
      <xsl:when test="$type = 'data'"               >DATA</xsl:when>
      <xsl:when test="$type = 'DayOfMonth'"         >DAYOFMONTH</xsl:when>
      <xsl:when test="$type = 'Exchange'"           >EXCHANGE</xsl:when>
      <xsl:when test="$type = 'float'"              >FLOAT</xsl:when>
      <xsl:when test="$type = 'int'"                >INT</xsl:when>
      <xsl:when test="$type = 'Length'"             >LENGTH</xsl:when>
      <xsl:when test="$type = 'LocalMktDate'"       >LOCALMKTDATE</xsl:when>
      <xsl:when test="$type = 'MonthYear'"          >MONTHYEAR</xsl:when>
      <xsl:when test="$type = 'MultipleCharValue'"  >MULTIPLECHARVALUE</xsl:when>
      <xsl:when test="$type = 'MultipleStringValue'">MULTIPLESTRINGVALUE</xsl:when>
      <xsl:when test="$type = 'NumInGroup'"         >NUMINGROUP</xsl:when>
      <xsl:when test="$type = 'Percentage'"         >PERCENTAGE</xsl:when>
      <xsl:when test="$type = 'Price'"              >PRICE</xsl:when>
      <xsl:when test="$type = 'PriceOffset'"        >PRICEOFFSET</xsl:when>
      <xsl:when test="$type = 'Qty'"                >QTY</xsl:when>
      <xsl:when test="$type = 'SeqNum'"             >SEQNUM</xsl:when>
      <xsl:when test="$type = 'String'"             >STRING</xsl:when>
      <xsl:when test="$type = 'UTCDateOnly'"        >UTCDATEONLY</xsl:when>
      <xsl:when test="$type = 'UTCTimeOnly'"        >UTCTIMEONLY</xsl:when>
      <xsl:when test="$type = 'UTCTimestamp'"       >UTCTIMESTAMP</xsl:when>
      <xsl:when test="//fixr:codeSet[@name=$type]">
        <xsl:call-template name="type"><xsl:with-param name="type" select="//fixr:codeSet[@name=$type]/@type"/></xsl:call-template>
      </xsl:when>
      <xsl:otherwise><xsl:value-of select="$type"/></xsl:otherwise>
    </xsl:choose>
  </xsl:template>


  <!-- Reachability support -->

  <xsl:template name="reachableFromMessages">
    <xsl:param name="targetType"/> <!-- 'C'|'G'|'F' -->
    <xsl:param name="targetId"/>
    <xsl:choose>
      <xsl:when test="$reachability='true'">
        <xsl:variable name="hits">
          <xsl:for-each select="/fixr:repository/fixr:messages/fixr:message[
              ($target='transport' and @category=$sessioncategory)
           or ($target='app'   and not(@category=$sessioncategory))
           ]/fixr:structure/*">
            <xsl:choose>
              <xsl:when test="self::fixr:componentRef">
                <xsl:call-template name="reaches">
                  <xsl:with-param name="fromType" select="'C'"/>
                  <xsl:with-param name="fromId" select="@id"/>
                  <xsl:with-param name="targetType" select="$targetType"/>
                  <xsl:with-param name="targetId" select="$targetId"/>
                </xsl:call-template>
              </xsl:when>

              <xsl:when test="self::fixr:groupRef">
                <xsl:call-template name="reaches">
                  <xsl:with-param name="fromType" select="'G'"/>
                  <xsl:with-param name="fromId" select="@id"/>
                  <xsl:with-param name="targetType" select="$targetType"/>
                  <xsl:with-param name="targetId" select="$targetId"/>
                </xsl:call-template>
              </xsl:when>

              <xsl:when test="self::fixr:fieldRef">
                <xsl:call-template name="reaches">
                  <xsl:with-param name="fromType" select="'F'"/>
                  <xsl:with-param name="fromId" select="@id"/>
                  <xsl:with-param name="targetType" select="$targetType"/>
                  <xsl:with-param name="targetId" select="$targetId"/>
                </xsl:call-template>
              </xsl:when>
            </xsl:choose>
          </xsl:for-each>
        </xsl:variable>

        <!-- true if any recursive call emitted '1' -->
        <xsl:value-of select="contains(string($hits),'1')"/>
      </xsl:when>
      <xsl:otherwise><xsl:value-of select="'true'"/></xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="reaches">
    <xsl:param name="fromType"/>   <!-- 'C'|'G'|'F' -->
    <xsl:param name="fromId"/>
    <xsl:param name="targetType"/> <!-- 'C'|'G'|'F' -->
    <xsl:param name="targetId"/>

    <xsl:choose>
      <xsl:when test="$fromType=$targetType and $fromId=$targetId">1</xsl:when>

      <!-- From a component -->
      <xsl:when test="$fromType='C'">
        <!-- Filter category on component, since app message may refer to session component like StandardHeader -->
        <xsl:for-each select="//fixr:component[@id=$fromId and
        (($target='transport' and @category=$sessioncategory) or ($target='app' and not(@category=$sessioncategory)))]/*">
          <xsl:choose>
            <xsl:when test="self::fixr:componentRef">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'C'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>

            <xsl:when test="self::fixr:groupRef">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'G'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>

            <xsl:when test="self::fixr:fieldRef">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'F'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>
          </xsl:choose>
        </xsl:for-each>
      </xsl:when>
      <!-- From a group -->
      <xsl:when test="$fromType='G'">
        <xsl:for-each select="//fixr:group[@id=$fromId]/*">
          <xsl:choose>
            <xsl:when test="self::fixr:componentRef">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'C'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>

            <xsl:when test="self::fixr:groupRef">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'G'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>

            <xsl:when test="self::fixr:fieldRef | self::fixr:numInGroup">
              <xsl:call-template name="reaches">
                <xsl:with-param name="fromType" select="'F'"/>
                <xsl:with-param name="fromId" select="@id"/>
                <xsl:with-param name="targetType" select="$targetType"/>
                <xsl:with-param name="targetId" select="$targetId"/>
              </xsl:call-template>
            </xsl:when>
          </xsl:choose>
        </xsl:for-each>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

</xsl:stylesheet>
