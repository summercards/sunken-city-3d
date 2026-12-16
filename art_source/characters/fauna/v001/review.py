"""Run from repository root with --import-assets when GLBs have no cache."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[4]/'scripts'))
import run_verification
run_verification.TESTS['visual-fauna-review']=('tools/fauna/review.gd',r'fauna check complete')
sys.argv.extend(['--label','fauna-assets','visual-fauna-review'])
sys.exit(run_verification.main())
