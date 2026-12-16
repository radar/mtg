require 'spec_helper'

RSpec.describe Magic::Game, "replacement effects -- chooser controls application order" do
  include_context "two player game"

  let!(:doubling_season) { ResolvePermanent("Doubling Season", owner: p1) }
  let!(:conclave_mentor) { ResolvePermanent("Conclave Mentor", owner: p1) }
  let!(:wood_elves) { ResolvePermanent("Wood Elves", owner: p1) }

  def counter_effect
    Magic::Effects::AddCounterToPermanent.new(
      source: wood_elves,
      counter_type: "+1/+1",
      target: wood_elves,
      amount: 1,
    )
  end

  it "applies a self-replacement before an ordinary replacement in either source order" do
    allow_any_instance_of(Magic::Cards::ConclaveMentor::AddMoreCounters).to receive(:category).and_return(:self_replacement)
    [[doubling_season, conclave_mentor], [conclave_mentor, doubling_season]].each_with_index do |sources, index|
      allow(game).to receive(:replacement_effect_sources).and_return(sources)
      game.add_effect(counter_effect)
      expect(wood_elves.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(4 * (index + 1))
    end
  end

  it "offers tied replacements to the affected player's agent" do
    p1.agent = Magic::Agent.new
    expect(p1.agent).to receive(:choose_replacement_effect) { |_, _, candidates| candidates.last }
    game.add_effect(counter_effect)
    expect(wood_elves.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(4)
  end

  context "when chooser applies doubling season first" do
    before do
      allow(p1).to receive(:choose_replacement_effect) do |replacement_effects:, **_args|
        replacement_effects.find { |effect| effect.is_a?(Magic::ReplacementEffect::CountersOnYourPermanentsDoubler) } || replacement_effects.first
      end
    end

    it "adds 3 counters" do
      game.add_effect(counter_effect)

      expect(wood_elves.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(3)
    end
  end

  context "when chooser applies conclave mentor first" do
    before do
      allow(p1).to receive(:choose_replacement_effect) do |replacement_effects:, **_args|
        replacement_effects.find { |effect| effect.is_a?(Magic::Cards::ConclaveMentor::AddMoreCounters) } || replacement_effects.first
      end
    end

    it "adds 4 counters" do
      game.add_effect(counter_effect)

      expect(wood_elves.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(4)
    end
  end
end
