# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever another nontoken permanent you control leaves the battlefield, choose one that hasn't been chosen this turn. Create a creature token with those characteristics." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Tokenmaker {2}{W}{U}
      Creature — Moonfolk Wizard
      Whenever another nontoken permanent you control leaves the battlefield, choose one that hasn't been chosen this turn. Create a creature token with those characteristics.
      • 2/2 white Fox with vigilance.
      • 1/2 blue Moonfolk with flying.
      • 1/1 black Rat with lifelink.
      2/5
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTokenmaker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:tokenmaker) { ResolvePermanent("Parsed Tokenmaker", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:angel) { ResolvePermanent("Serra Angel", owner: p1) }

  def tokens = p1.creatures.select(&:token?)

  def lose(permanent)
    permanent.destroy!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates the chosen token" do
    lose(bears)
    game.resolve_choice!(mode: :fox)

    expect(tokens.map(&:name)).to eq(["Fox"])
    expect(tokens.first.power).to eq(2)
  end

  it "does not offer a mode already chosen this turn" do
    lose(bears)
    game.resolve_choice!(mode: :fox)
    lose(angel)

    expect(game.choices.last.choices).to contain_exactly(:moonfolk, :rat)
  end

  it "ignores tokens leaving" do
    lose(bears)
    game.resolve_choice!(mode: :rat)
    lose(tokens.first)

    expect(game.choices).to be_empty
  end

  it "takes the first available mode when skipped" do
    lose(bears)
    game.skip_choice!

    expect(tokens.map(&:name)).to eq(["Fox"])
  end
end
