

*/

*setup paths

	**Automated computer-specific relative paths for STATA**
		clear all


		set obs 1
		gen computer= c(username)
		
		
		

		*Relative Path(s)
			
			
			if computer == "harry" {
				global master "C:\Users\harry\Personal\MyProjects\NDMA"
				
			}
			
			
			*I can make folders here before setting relative paths
			
			capture mkdir "$master/RAW-FILES" /*example*/
			
			capture mkdir "$master/TEST"
			
			*####################################################################
			*Lets check for errors after running code block
			*###################################################################
				di _rc /*693 - folder already exist, 0== no errors*/
				
				
				
			
			*All raw data folders
			{
			global raw					"$master\raw"	
			
			global intermediate			"$master\intermediate"	
			
			global clean 				"$master\clean"	
			
			global scripts				"$master\do_revised_oct_19_2025"
			
			global output			"$master\output"
			
			}
