# FIX Orchestra to QuickFIX 

This is an XSLT 1.0 styleheet to generate QuickFIX data dictionaries from a FIX Orchestra specification. 

It has been verified against the NGM Elasticia FIX Protocol Orchestra specification.

## How to Run

Generate data dictionary files from your custom Orchestra specification:

	xsltproc --string-param target transport \
	  orchestra2quickfix.xslt custom-orchestra.xml \
	  > Custom.FIXT11.xml
	
	xsltproc --string-param target app \
	  orchestra2quickfix.xslt custom-orchestra.xml \
	  > Custom.FIXLatest.xml

Then use them as follows in e.g. QuickFIX/J:

	AppDataDictionary=Custom.FIXLatest.xml
	TransportDataDictionary=Custom.FIXT11.xml

## Reachability Check

The stylesheet does a reachability check for each component and field, in order to generate a minimal QuickFIX data dictionary. Thus, the FIXT output will only contain transport level fields and components.

However, this reachability check may be expensive for larger Orchestra specifications. To disable the reachability check, and thus produce a non-optimal output, set:

	--string-param reachability false