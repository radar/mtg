# frozen_string_literal: true

require "spec_helper"

RSpec.describe "PermanentTarget qualifiers" do
  include_context "two player game"

  def source_for(rules_text, type: "Instant")
    Magic::CardGenerator.generate(Magic::CardParser.parse("Parsed Qualifier Test {1}{B}\n#{type}\n#{rules_text}\n"))
  end

  describe "Destroy target nonblack creature" do
    before do
      unless Magic::Cards.const_defined?(:ParsedNonblackDoom)
        text = "Parsed Nonblack Doom {1}{B}\nInstant\nDestroy target nonblack creature.\n"
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
    end

    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let!(:nighthawk) { ResolvePermanent("Vampire Nighthawk", owner: p2) }
    let(:doom) { Card("Parsed Nonblack Doom", owner: p1) }

    it "destroys a non-black creature" do
      p1.hand.add(doom)
      p1.add_mana(black: 2)
      p1.cast(card: doom) do |action|
        action.pay_mana(black: 1, generic: { black: 1 })
        action.targeting(bears)
      end
      game.stack.resolve!
      game.settle!

      expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
    end

    it "cannot target a black creature" do
      p1.hand.add(doom)
      p1.add_mana(black: 2)

      expect do
        p1.cast(card: doom) do |action|
          action.pay_mana(black: 1, generic: { black: 1 })
          action.targeting(nighthawk)
        end
      end.to raise_error(StandardError)
    end
  end

  it "parses a colour adjective" do
    expect(source_for("Destroy target black creature.")).to include("creatures.select { _1.colors.include?(:black) }")
  end

  it "parses nonbasic and non-hyphenated negations" do
    expect(source_for("Destroy target nonbasic land.")).to include("lands.reject(&:basic_land?)")
    expect(source_for("Destroy target noncreature artifact.")).to include("artifacts.reject(&:creature?)")
  end

  it "parses power, toughness and keyword qualifiers" do
    expect(source_for("Destroy target creature with power 4 or greater.")).to include("select { _1.power >= 4 }")
    expect(source_for("Destroy target creature with toughness 2 or less.")).to include("select { _1.toughness <= 2 }")
    expect(source_for("Destroy target creature with first strike.")).to include("Keywords::FIRST_STRIKE")
  end

  it "parses extra unions and 'defending player controls'" do
    expect(source_for("Destroy target artifact or land.")).to include("battlefield.artifacts + battlefield.lands")
    expect(source_for("Destroy target creature defending player controls.")).to include("battlefield.not_controlled_by(controller).creatures")
  end

  it "counts these cards as fully parseable" do
    text = "Parsed Qualifier Test {1}{B}\nInstant\nExile target nonland permanent an opponent controls.\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end
end
