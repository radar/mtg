# frozen_string_literal: true

require "spec_helper"

RSpec.describe "This ability costs {4}{B} less to activate if you've drawn three or more cards this turn." do
  include_context "two player game"
  let(:on_the_draw) { true }

  let(:text) do
    "Parsed Thirst Spirit {2}{B}\nCreature — Spirit\n{4}{B}: Each opponent loses 2 life and you gain 2 life. This ability costs {4}{B} less to activate if you've drawn three or more cards this turn. Activate only once each turn.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedThirstSpirit)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    7.times { p1.library.add(Card("Grizzly Bears", owner: p1)) }
  end

  let!(:spirit) { ResolvePermanent("Parsed Thirst Spirit", owner: p1) }

  def ability = spirit.activated_abilities.first

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  # The draw step already drew one card this turn.
  it "costs {4}{B} until three cards are drawn this turn" do
    expect(ability.costs.first.cost).to include(generic: 4, black: 1)
    p1.draw!
    game.settle!
    expect(ability.costs.first.cost).to include(generic: 4, black: 1)
  end

  it "costs nothing once three cards were drawn this turn" do
    2.times { p1.draw! }
    game.settle!
    expect(ability.costs.first).to be_zero

    p2_life = p2.life
    p1_life = p1.life
    p1.activate_ability(ability: ability)
    game.stack.resolve!
    expect(p2.life).to eq(p2_life - 2)
    expect(p1.life).to eq(p1_life + 2)
  end
end

RSpec.describe "This ability costs {1} less to activate for each other artifact you control." do
  include_context "two player game"

  let(:text) do
    "Parsed Artifact Adapter {2}{U}\nArtifact Creature — Drake\n{6}{B}: Adapt 4. This ability costs {1} less to activate for each other artifact you control.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedArtifactAdapter)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:adapter) { ResolvePermanent("Parsed Artifact Adapter", owner: p1) }

  def cost = adapter.activated_abilities.first.costs.first.cost

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "costs {6}{B} with no other artifacts" do
    expect(cost).to include(generic: 6, black: 1)
  end

  it "costs {1} less for each other artifact, but not for itself" do
    2.times { ResolvePermanent("Panharmonicon", owner: p1) }
    expect(cost).to include(generic: 4, black: 1)
  end

  it "does not count an opponent's artifacts" do
    ResolvePermanent("Panharmonicon", owner: p2)
    expect(cost).to include(generic: 6, black: 1)
  end
end

RSpec.describe "This ability costs {1} less to activate for each quest counter on ~." do
  include_context "two player game"

  let(:text) do
    "Parsed Quest Reviver {B}\nEnchantment\n{5}{B}, Sacrifice ~: Put target creature card from a graveyard onto the battlefield under your control. This ability costs {1} less to activate for each quest counter on ~. Activate only as a sorcery.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedQuestReviver)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:quest) { ResolvePermanent("Parsed Quest Reviver", owner: p1) }

  def mana_cost = quest.activated_abilities.first.costs.find { _1.is_a?(Magic::Costs::Mana) }.cost

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "costs {5}{B} with no quest counters" do
    expect(mana_cost).to include(generic: 5, black: 1)
  end

  it "costs {1} less for each quest counter" do
    quest.add_counter(Magic::Counters::Quest, amount: 3)
    expect(mana_cost).to include(generic: 2, black: 1)
  end
end
