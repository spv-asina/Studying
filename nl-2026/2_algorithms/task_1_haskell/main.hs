import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)
import Text.Read (readMaybe)

determinant :: [[Integer]] -> Integer
determinant [] = 1
determinant [[value]] = value
determinant matrix = sum
    [ sign column * value * determinant (minor column)
    | (column, value) <- zip [0..] (head matrix)
    ]
  where
    sign column = if even column then 1 else -1
    minor column = map (\row -> take column row ++ drop (column + 1) row) (tail matrix)

rows :: Int -> [Integer] -> [[Integer]]
rows _ [] = []
rows width values = take width values : rows width (drop width values)

solve :: String -> Either String Integer
solve input = case traverse readMaybe (words input) :: Maybe [Integer] of
    Nothing -> Left "all input values must be integers"
    Just [] -> Left "expected matrix size and its elements"
    Just (size : values)
        | size < 1 || size > 5 -> Left "matrix size must be 1..5"
        | length values /= width * width -> Left "expected exactly n*n matrix elements"
        | otherwise -> Right (determinant (rows width values))
      where width = fromInteger size

main :: IO ()
main = do
    input <- getContents
    case solve input of
        Left message -> do
            hPutStrLn stderr ("error: " ++ message)
            exitFailure
        Right value -> putStrLn ("determinant=" ++ show value)
