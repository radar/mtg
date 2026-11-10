# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever one or more other Cats you control die, you may exile ~, then return him to the battlefield transformed under his owner's control." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Pariah {1}{W}
      Legendary Creature — Cat Warrior
      Whenever one or more other Cats you control die, you may exile ~, then return him to the battlefield transformed under his owner's control.
      2/2
      ----
      Parsed Avenger
      Color Indicator: White
      Legendary Creature — Cat Warrior
      3/3
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPariah)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedTabby)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse("Parsed Tabby {W}\nCreature — Cat\n1/1\n")))
    end
    go_to_main_phase!
  end

  let!(:pariah) { ResolvePermanent("Parsed Pariah", owner: p1) }
  let!(:cat) { ResolvePermanent("Parsed Tabby", owner: p1) }

  before { game.settle! }

  def names = p1.creatures.map(&:name)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "may transform when another Cat dies" do
    cat.destroy!
    game.settle!
    game.resolve_choice!
    game.settle!

    expect(names).to eq(["Parsed Avenger"])
  end

  it "may decline" do
    cat.destroy!
    game.settle!
    game.skip_choice!
    game.settle!

    expect(names).to eq(["Parsed Pariah"])
  end

  it "ignores a non-Cat dying" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    bears.destroy!
    game.settle!

    expect(game.choices).to be_empty
  end
end
