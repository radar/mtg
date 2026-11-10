# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast a spell that targets ~" do
  include_context "two player game"

  let(:text) do
    "Parsed Heroic Squire {1}{W}\nCreature — Human Soldier\n" \
      "Whenever you cast a spell that targets ~, put a +1/+1 counter on ~.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHeroicSquire)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast_growth_on(target)
    p1.add_mana(green: 2)
    p1.cast(card: Card("Titanic Growth", owner: p1)) { |a| a.pay_mana(generic: { green: 1 }, green: 1); a.targeting(target) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a counter on it when you cast a spell targeting it" do
    squire = ResolvePermanent("Parsed Heroic Squire")
    cast_growth_on(squire)

    expect(squire.power).to be > 1
    expect(squire.toughness).to eq(squire.power)
    expect(squire.power).to eq(6)
  end

  it "does nothing when the spell targets another creature" do
    squire = ResolvePermanent("Parsed Heroic Squire")
    bears = ResolvePermanent("Grizzly Bears")
    cast_growth_on(bears)

    expect(squire.power).to eq(1)
  end
end
