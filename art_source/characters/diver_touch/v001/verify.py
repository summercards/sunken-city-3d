import sys
sys.path.insert(0,'scripts')
import run_verification as runner
runner.TESTS['visual-diver-touch']=('tests/test_diver_touch.gd',r'\[diver-touch\] [1-9]\d* checks, 0 failures')
sys.exit(runner.main())
